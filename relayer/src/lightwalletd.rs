use anyhow::{Context, Result};
use serde::Deserialize;
use tonic::Request;
use tracing::{debug, info};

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
    pub proof_blob: String,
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

        let update = SaplingUpdate {
            height: response.height,
            new_root: bytes_to_hex(&response.sapling_commitment_tree),
            parent_root: bytes_to_hex(&response.hash),
            proof_blob: bytes_to_hex(&response.orchard_commitment_tree),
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
