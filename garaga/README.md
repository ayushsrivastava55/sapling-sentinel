# Garaga Integration Guide

This repo now ships with Noir circuits that already include Poseidon-based Merkle logic. To produce a Starknet verifier via [Garaga](https://github.com/keep-starknet-strange/garaga), follow these steps locally (requires Rust, `nargo`, and the `garaga` CLI installed on your workstation):

1. **Install Garaga:**
   ```bash
   cargo install --locked garaga
   ```
   > If you already have Garaga installed, update with `cargo install --locked garaga --force`.

2. **Compile the Noir circuit:**
   ```bash
   cd circuits/merkle_inclusion
   nargo compile --workspace
   ```
   This produces `target/merkle_inclusion.json`, `target/Prover.toml`, and ACIR artifacts consumed by Garaga.

3. **Copy `garaga/config.example.toml` → `garaga/config.toml`** and adjust paths/output filenames if your workspace differs. The defaults expect the repo root layout shipped here.

4. **Generate the Starknet verifier contract:**
   ```bash
   cd garaga
   garaga prove --config config.toml --generate-cairo ../contracts/src/generated/garaga_merkle.cairo
   ```
   The command emits Cairo code plus an ABI JSON under `contracts/src/generated/`. Check in the generated Cairo if you want deterministic builds; otherwise, re-run Garaga whenever you update the Noir circuit.

5. **Wire the verifier into Starknet contracts:**
   - In `contracts/src/sapling_sentinel_verifier.cairo`, import the generated module (see the placeholder `mod generated_verifier;` line) and forward `verify_root_update` / `verify_note_inclusion` to the functions produced by Garaga.
   - Rebuild contracts with `scarb build` and run tests (`scarb test`).

6. **Relayer integration:**
   After generating the verifier, update the relayer to serialize proofs exactly as Garaga’s ABI expects (usually `Vec<felt252>`). The placeholder `proof_blob` field in `SaplingSentinelState::submit_root` should be replaced with an `Array<felt252>` once you know the calldata layout.

> **Tip:** Garaga caches compiled circuits under `~/.garaga`. If you change the Noir circuit (new gates or hash), delete the cache or bump the circuit name to avoid stale artifacts.

For reference, the Noir packages already depend on `noir-lang/poseidon@v0.1.0`, so no manual edits are needed before running Garaga.
