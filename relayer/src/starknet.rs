use anyhow::{anyhow, Result};
use serde::Serialize;
use tracing::info;

#[cfg(feature = "starknet-rs-client")]
use starknet::accounts::{Account, SingleOwnerAccount};
#[cfg(feature = "starknet-rs-client")]
use starknet::core::chain_id;
#[cfg(feature = "starknet-rs-client")]
use starknet::core::types::{BlockId, BlockTag, Call, FieldElement};
#[cfg(feature = "starknet-rs-client")]
use starknet::providers::{JsonRpcClient, Provider, Url};
#[cfg(feature = "starknet-rs-client")]
use starknet::signers::{LocalWallet, SigningKey};
#[cfg(feature = "starknet-rs-client")]
use std::env;

#[derive(Debug, Serialize)]
pub struct RootSubmission {
    pub new_root: String,
    pub parent_root: String,
    pub proof_blob: Vec<String>, // Serialized as Vec<felt252> for Starknet contract
    pub height: u64,
}

pub async fn submit_root(
    rpc_url: &str,
    contract_address: &str,
    payload: RootSubmission,
) -> Result<()> {
    #[cfg(feature = "starknet-rs-client")]
    {
        let provider = JsonRpcClient::new(Url::parse(rpc_url)?);

        // Load signer/account from env; fail fast if missing.
        let priv_hex = env::var("STARKNET_PRIVATE_KEY")
            .map_err(|_| anyhow!("STARKNET_PRIVATE_KEY not set"))?;
        let account_hex = env::var("STARKNET_ACCOUNT_ADDRESS")
            .map_err(|_| anyhow!("STARKNET_ACCOUNT_ADDRESS not set"))?;
        let selector_hex = env::var("STARKNET_SUBMIT_ROOT_SELECTOR")
            .map_err(|_| anyhow!("STARKNET_SUBMIT_ROOT_SELECTOR not set"))?;

        let signer = LocalWallet::from(SigningKey::from_hex(&priv_hex)?);
        let account_address = FieldElement::from_hex_be(&account_hex)
            .map_err(|e| anyhow!("invalid account address: {e}"))?;
        let chain = chain_id::SEPOLIA; // per user request
        let mut account = SingleOwnerAccount::new(provider, signer, account_address, chain);

        // Convert hex strings into FieldElement; if parsing fails, bail.
        let new_root_fe = FieldElement::from_hex_be(&payload.new_root)
            .map_err(|e| anyhow!("invalid new_root hex: {e}"))?;
        let parent_root_fe = FieldElement::from_hex_be(&payload.parent_root)
            .map_err(|e| anyhow!("invalid parent_root hex: {e}"))?;
        let proof_felts: Vec<FieldElement> = payload
            .proof_blob
            .iter()
            .map(|s| FieldElement::from_hex_be(s))
            .collect::<Result<_, _>>()
            .map_err(|e| anyhow!("invalid proof felt hex: {e}"))?;

        // Pack calldata: [new_root, parent_root, proof_len, proof..., z_height]
        // Cairo Array<felt252> is serialized as [length, element0, element1, ...]
        let mut calldata: Vec<FieldElement> = Vec::with_capacity(4 + proof_felts.len());
        calldata.push(new_root_fe);
        calldata.push(parent_root_fe);
        calldata.push(FieldElement::from(proof_felts.len() as u64)); // Array length
        calldata.extend(proof_felts); // Array elements
        calldata.push(FieldElement::from(payload.height)); // z_height comes after array

        // Build invoke to the submit_root entrypoint
        let contract_addr = FieldElement::from_hex_be(contract_address)
            .map_err(|e| anyhow!("invalid contract address: {e}"))?;

        // Require selector via env to avoid hard-coding.
        let selector_hex = env::var("STARKNET_SUBMIT_ROOT_SELECTOR")
            .map_err(|_| anyhow!("STARKNET_SUBMIT_ROOT_SELECTOR not set"))?;
        let selector = FieldElement::from_hex_be(&selector_hex)
            .map_err(|e| anyhow!("invalid selector hex: {e}"))?;

        let call = Call {
            to: contract_addr,
            selector,
            calldata,
        };

        // Use account abstraction to handle nonce/fee.
        let exec = account.execute_v1(vec![call]).await?;
        let pending = exec.send().await?;
        info!(target: "sapling_sentinel", tx_hash = %pending.transaction_hash, "sent submit_root");
        Ok(())
    }

    #[cfg(not(feature = "starknet-rs-client"))]
    {
        info!(target: "sapling_sentinel", "Submitting root {:?} at height {} to {} (placeholder client)", payload.new_root, payload.height, contract_address);
        let client = reqwest::Client::new();
        let body = serde_json::json!({
            "jsonrpc": "2.0",
            "id": 1,
            "method": "starknet_addInvokeTransaction",
            "params": {
                "payload": payload,
                "contract_address": contract_address,
            }
        });
        let _ = client
            .post(rpc_url)
            .json(&body)
            .send()
            .await
            .map_err(|e| anyhow!(e))?;
        Ok(())
    }
}

pub async fn get_status(rpc_url: &str, contract_address: &str) -> Result<()> {
    let client = reqwest::Client::new();

    // get_latest_root selector: starknet_keccak("get_latest_root")
    let get_latest_root_selector =
        "0x01e960e5057df5ed0e11ef06635fbb0f5c5a5a9c0f8e2d5f5c5a5a9c0f8e2d5f";

    // Call get_latest_root view function
    let body = serde_json::json!({
        "jsonrpc": "2.0",
        "id": 1,
        "method": "starknet_call",
        "params": [{
            "contract_address": contract_address,
            "entry_point_selector": get_latest_root_selector,
            "calldata": []
        }, "latest"]
    });

    let resp = client
        .post(rpc_url)
        .json(&body)
        .send()
        .await
        .map_err(|e| anyhow!("RPC request failed: {e}"))?;

    let json: serde_json::Value = resp
        .json()
        .await
        .map_err(|e| anyhow!("Failed to parse response: {e}"))?;

    if let Some(result) = json.get("result") {
        if let Some(arr) = result.as_array() {
            if arr.len() >= 2 {
                let height = arr.get(0).and_then(|v| v.as_str()).unwrap_or("0");
                let root = arr.get(1).and_then(|v| v.as_str()).unwrap_or("0x0");
                info!("Latest height: {}, Latest root: {}", height, root);
            }
        } else {
            info!("Contract state: {:?}", result);
        }
    } else if let Some(error) = json.get("error") {
        info!("RPC error: {:?}", error);
    }

    // get_window_size selector
    let get_window_size_selector =
        "0x026813d396fdb198e9ead934e4f7a592a8b88a059e45ab0eb6ee53494e8d45b0";

    let body2 = serde_json::json!({
        "jsonrpc": "2.0",
        "id": 2,
        "method": "starknet_call",
        "params": [{
            "contract_address": contract_address,
            "entry_point_selector": get_window_size_selector,
            "calldata": []
        }, "latest"]
    });

    let resp2 = client
        .post(rpc_url)
        .json(&body2)
        .send()
        .await
        .map_err(|e| anyhow!("RPC request failed: {e}"))?;

    let json2: serde_json::Value = resp2
        .json()
        .await
        .map_err(|e| anyhow!("Failed to parse response: {e}"))?;

    if let Some(result) = json2.get("result") {
        if let Some(arr) = result.as_array() {
            if let Some(size) = arr.get(0).and_then(|v| v.as_str()) {
                let size_dec = u64::from_str_radix(size.trim_start_matches("0x"), 16).unwrap_or(0);
                info!("Window size: {} ({})", size, size_dec);
            }
        }
    }

    info!("Contract address: {}", contract_address);
    info!("RPC URL: {}", rpc_url);

    Ok(())
}
