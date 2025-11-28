use anyhow::Result;
use serde::Deserialize;
use std::path::Path;

#[derive(Debug, Deserialize, Clone)]
pub struct Settings {
    pub lightwalletd_endpoint: String,
    pub starknet_rpc_url: String,
    pub contract_address: String,
    pub prover_endpoint: Option<String>, // TODO: Used for proof generation service integration
    #[serde(default = "default_poll_interval_secs")]
    pub poll_interval_secs: u64,
    #[serde(default = "default_batch_size")]
    pub batch_size: u32,
    pub persistence_path: Option<String>,
}

fn default_poll_interval_secs() -> u64 {
    15
}

fn default_batch_size() -> u32 {
    10
}

impl Settings {
    pub fn load<P: AsRef<Path>>(path: P) -> Result<Self> {
        let builder = config::Config::builder()
            .add_source(config::File::with_name(path.as_ref().to_str().unwrap()))
            .add_source(config::Environment::with_prefix("SAPLING_SENTINEL"));
        Ok(builder.build()?.try_deserialize()?)
    }
}
