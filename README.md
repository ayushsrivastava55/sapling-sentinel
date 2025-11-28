# Sapling Sentinel

Sapling Sentinel is a Starknet-native light client for Zcash Sapling roots. This repo currently contains:

- `sapling-sentinel-prd.md` – product requirements document.
- `sapling-sentinel-resources.md` – curated reference links.
- `contracts/` – Scarb workspace for Cairo contracts (state + verifier stubs).
- `relayer/` – Rust async service scaffold for ingesting Zcash data and submitting Starknet transactions.

## Getting Started

### Cairo Contracts
1. Install [Scarb](https://docs.swmansion.com/scarb/download.html) and Starknet Foundry (`snforge`, `sncast`).
2. Build the contracts:
   ```bash
   cd contracts
   scarb build
   ```
3. Run the built-in unit tests (covers storage + root submission guards):
   ```bash
   scarb test
   ```
4. Once the verifier is implemented, deploy via Foundry:
   ```bash
   snforge test
   sncast --profile testnet declare sapling_sentinel_state
   ```

### Relayer Service
1. Install Rust 1.76+.
2. Ensure the bundled proto (`relayer/proto/compact_formats.proto`) matches the lightwalletd version you target. Swap it with the upstream Zcash proto when ready.
3. Copy `relayer/config/relayer.toml` and update endpoints (lightwalletd, Starknet RPC, contract address). Set `persistence_path` to where the relayer should store the last processed height.
4. Run the relayer loop:
   ```bash
   cd relayer
   cargo run -- --config config/relayer.toml run
   ```
   The current implementation connects to lightwalletd via gRPC, but proof generation + Starknet invoke signing still need to be wired.

## Next Steps

- Integrate Noir + Garaga proof verification inside `contracts/src/sapling_sentinel_verifier.cairo`.
- Flesh out the relayer's lightwalletd client, proof generation, and Starknet invoke logic.
- Add integration tests for root submission + note verification once cryptographic gadgets land.
