use anyhow::Result;
use serde::{Deserialize, Serialize};
use tokio::fs;

#[derive(Debug, Serialize, Deserialize, Default, Clone)]
pub struct RelayerState {
    pub last_height: u64,
    pub last_root: String,
}

pub async fn load(path: &str) -> Result<RelayerState> {
    match fs::read(path).await {
        Ok(bytes) => Ok(serde_json::from_slice(&bytes)?),
        Err(_) => Ok(RelayerState { last_height: 0, last_root: "0x0".to_string() }),
    }
}

pub async fn save(path: &str, state: &RelayerState) -> Result<()> {
    if let Some(parent) = std::path::Path::new(path).parent() {
        if !parent.exists() {
            fs::create_dir_all(parent).await?;
        }
    }
    let bytes = serde_json::to_vec_pretty(state)?;
    fs::write(path, bytes).await?;
    Ok(())
}
