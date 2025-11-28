use anyhow::{anyhow, Result};
use serde::Serialize;
use tracing::info;

#[derive(Debug, Serialize)]
pub struct RootSubmission {
    pub new_root: String,
    pub parent_root: String,
    pub proof_blob: String,
    pub height: u64,
}

pub async fn submit_root(
    rpc_url: &str,
    contract_address: &str,
    payload: RootSubmission,
) -> Result<()> {
    // Placeholder for Starknet RPC; integrate sncast bindings or starknet-rs later.
    info!(target: "sapling_sentinel", "Submitting root {:?} at height {} to {}", payload.new_root, payload.height, contract_address);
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

pub async fn get_status(_rpc_url: &str, _contract_address: &str) -> Result<()> {
    // TODO: query Starknet for latest root/height via view call.
    Ok(())
}
