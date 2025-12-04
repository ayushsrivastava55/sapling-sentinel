//! Proof generation module for Sapling Sentinel
//!
//! This module handles generating HONK proofs for Merkle inclusion verification
//! using the bb prover and garaga calldata generation.

use anyhow::{anyhow, Context, Result};
use std::fs;
use std::path::Path;
use std::process::Command;
use tracing::{debug, info};

/// Configuration for the prover
pub struct ProverConfig {
    pub circuit_path: String,
    pub bb_path: String,
    pub vk_path: String,
}

impl Default for ProverConfig {
    fn default() -> Self {
        Self {
            circuit_path: "circuits/merkle_inclusion".to_string(),
            bb_path: std::env::var("BB_PATH").unwrap_or_else(|_| "bb".to_string()),
            vk_path: "circuits/merkle_inclusion/target/vk/vk".to_string(),
        }
    }
}

/// Generate a Merkle inclusion proof
///
/// # Arguments
/// * `leaf` - The leaf value to prove inclusion for
/// * `path` - The Merkle path (sibling hashes)
/// * `indices` - Bit flags indicating left/right at each level
/// * `root` - The expected Merkle root
/// * `config` - Prover configuration
///
/// # Returns
/// A vector of felt252 strings representing the proof calldata
pub fn generate_proof(
    leaf: &str,
    path: &[&str; 15],
    indices: u32,
    path_len: u32,
    root: &str,
    config: &ProverConfig,
) -> Result<Vec<String>> {
    let circuit_dir = Path::new(&config.circuit_path);
    let target_dir = circuit_dir.join("target");

    // Create Prover.toml with the inputs
    let prover_toml = format!(
        r#"# Generated proof inputs
leaf = "{}"
path_0 = "{}"
path_1 = "{}"
path_2 = "{}"
path_3 = "{}"
path_4 = "{}"
path_5 = "{}"
path_6 = "{}"
path_7 = "{}"
path_8 = "{}"
path_9 = "{}"
path_10 = "{}"
path_11 = "{}"
path_12 = "{}"
path_13 = "{}"
path_14 = "{}"
root = "{}"
indices = "{}"
path_len = "{}"
"#,
        leaf,
        path[0],
        path[1],
        path[2],
        path[3],
        path[4],
        path[5],
        path[6],
        path[7],
        path[8],
        path[9],
        path[10],
        path[11],
        path[12],
        path[13],
        path[14],
        root,
        indices,
        path_len
    );

    fs::write(circuit_dir.join("Prover.toml"), &prover_toml)
        .context("Failed to write Prover.toml")?;

    debug!(target: "sapling_sentinel", "Generated Prover.toml");

    // Execute nargo to generate witness
    let nargo_output = Command::new("nargo")
        .arg("execute")
        .current_dir(circuit_dir)
        .output()
        .context("Failed to execute nargo")?;

    if !nargo_output.status.success() {
        return Err(anyhow!(
            "nargo execute failed: {}",
            String::from_utf8_lossy(&nargo_output.stderr)
        ));
    }

    debug!(target: "sapling_sentinel", "Generated witness");

    // Generate proof with bb
    let proof_dir = target_dir.join("proof_output");
    fs::create_dir_all(&proof_dir).ok();

    let bb_output = Command::new(&config.bb_path)
        .args([
            "prove",
            "-s",
            "ultra_honk",
            "-b",
            target_dir.join("merkle_inclusion.json").to_str().unwrap(),
            "-w",
            target_dir.join("merkle_inclusion.gz").to_str().unwrap(),
            "-o",
            proof_dir.to_str().unwrap(),
            "--oracle_hash",
            "starknet",
        ])
        .output()
        .context("Failed to execute bb prove")?;

    if !bb_output.status.success() {
        return Err(anyhow!(
            "bb prove failed: {}",
            String::from_utf8_lossy(&bb_output.stderr)
        ));
    }

    info!(target: "sapling_sentinel", "Generated HONK proof");

    // Generate calldata with garaga
    let calldata_output = Command::new("garaga")
        .args([
            "calldata",
            "--system",
            "ultra_starknet_honk",
            "--proof",
            proof_dir.join("proof").to_str().unwrap(),
            "--vk",
            &config.vk_path,
            "--public-inputs",
            proof_dir.join("public_inputs").to_str().unwrap(),
            "--format",
            "array",
        ])
        .output()
        .context("Failed to execute garaga calldata")?;

    if !calldata_output.status.success() {
        return Err(anyhow!(
            "garaga calldata failed: {}",
            String::from_utf8_lossy(&calldata_output.stderr)
        ));
    }

    // Parse the calldata output
    let calldata_str = String::from_utf8_lossy(&calldata_output.stdout);
    let calldata: Vec<String> = calldata_str
        .trim()
        .trim_start_matches('[')
        .trim_end_matches(']')
        .split(',')
        .map(|s| s.trim().trim_matches('"').to_string())
        .filter(|s| !s.is_empty())
        .collect();

    info!(target: "sapling_sentinel", calldata_len = calldata.len(), "Generated proof calldata");

    Ok(calldata)
}

/// Load pre-generated proof calldata from a file
///
/// This is useful for testing or when proofs are generated offline
pub fn load_proof_calldata(path: &str) -> Result<Vec<String>> {
    let content = fs::read_to_string(path).context("Failed to read proof calldata file")?;

    let calldata: Vec<String> = content
        .lines()
        .map(|s| s.trim().to_string())
        .filter(|s| !s.is_empty())
        .collect();

    Ok(calldata)
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn test_load_proof_calldata() {
        // This test requires the proof_calldata.txt file to exist
        let result = load_proof_calldata("../sapling_verifier/tests/proof_calldata.txt");
        if let Ok(calldata) = result {
            assert!(!calldata.is_empty());
            assert!(calldata[0].starts_with("0x"));
        }
    }
}
