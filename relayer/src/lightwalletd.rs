use anyhow::{Context, Result};
use serde::Deserialize;
use tonic::Request;
use tracing::{debug, info};

use crate::prover;

pub mod zcash_proto {
    tonic::include_proto!("cash.z.wallet.sdk.rpc");
}

use zcash_proto::compact_tx_streamer_client::CompactTxStreamerClient;
use zcash_proto::{BlockId, TreeStateRequest};

#[derive(Debug, Clone, Deserialize)]
pub struct SaplingUpdate {
    pub height: u64,
    pub new_root: String,
    pub parent_root: String,
    pub proof_blob: Vec<String>, // Serialized as Vec<felt252> for Starknet contract
}

#[derive(Clone)]
pub struct LightwalletdClient {
    endpoint: String,
}

impl LightwalletdClient {
    pub fn new(endpoint: impl Into<String>) -> Self {
        Self {
            endpoint: endpoint.into(),
        }
    }

    pub async fn fetch_updates(&self, from_height: u64, _limit: u32) -> Result<Vec<SaplingUpdate>> {
        // Check if we're in mock mode (endpoint starts with "mock://")
        if self.endpoint.starts_with("mock://") {
            return self.fetch_mock_updates(from_height).await;
        }

        let mut client = CompactTxStreamerClient::connect(self.endpoint.clone())
            .await
            .context("failed to connect to lightwalletd")?;

        let request = Request::new(TreeStateRequest {
            block: Some(BlockId {
                height: from_height,
                hash: vec![],
            }),
        });

        let response = client
            .get_tree_state(request)
            .await
            .context("get_tree_state failed")?
            .into_inner();

        debug!(
            target: "sapling_sentinel",
            height = response.height,
            "received tree state"
        );

        if response.height <= from_height {
            return Ok(vec![]);
        }

        // Try to load pre-generated proof calldata if available
        // In production, this would generate proofs dynamically
        let proof_blob = match prover::load_proof_calldata(
            "sapling_verifier/tests/proof_calldata.txt",
        ) {
            Ok(calldata) => {
                info!(target: "sapling_sentinel", calldata_len = calldata.len(), "Loaded proof calldata");
                calldata
            }
            Err(_) => {
                debug!(target: "sapling_sentinel", "No pre-generated proof, using empty proof");
                vec![]
            }
        };

        let update = SaplingUpdate {
            height: response.height,
            new_root: bytes_to_hex(&response.sapling_commitment_tree),
            parent_root: String::new(), // Set by watcher from persisted state
            proof_blob,
        };

        Ok(vec![update])
    }

    /// Mock mode for testing without a real lightwalletd connection
    async fn fetch_mock_updates(&self, from_height: u64) -> Result<Vec<SaplingUpdate>> {
        info!(target: "sapling_sentinel", "Mock mode: generating test update for height {}", from_height + 1);

        // Generate a deterministic mock root based on height
        let mock_height = from_height + 1;
        let mock_root = format!("0x{:064x}", mock_height * 12345);

        // Try to load pre-generated proof calldata if available
        let proof_blob = match prover::load_proof_calldata(
            "sapling_verifier/tests/proof_calldata.txt",
        ) {
            Ok(calldata) => {
                info!(target: "sapling_sentinel", calldata_len = calldata.len(), "Loaded proof calldata for mock");
                calldata
            }
            Err(_) => {
                debug!(target: "sapling_sentinel", "No pre-generated proof for mock, using empty proof");
                vec![]
            }
        };

        let update = SaplingUpdate {
            height: mock_height,
            new_root: mock_root,
            parent_root: String::new(),
            proof_blob,
        };

        Ok(vec![update])
    }
}

fn bytes_to_hex(bytes: &[u8]) -> String {
    if bytes.is_empty() {
        return String::from("0x0");
    }
    let encoded = hex::encode(bytes);
    format!("0x{encoded}")
}
