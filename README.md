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

## Garaga / Noir Proof Pipeline

The circuits folder already contains Poseidon-based Noir programs (`merkle_inclusion`, `garaga_merkle_step`). A `garaga` helper directory now documents how to produce Starknet verifier contracts from those circuits. See `garaga/README.md` for full instructions:

1. Install the `garaga` CLI with `cargo install --locked garaga`.
2. Compile the circuit with `nargo compile`.
3. Duplicate `garaga/config.example.toml` → `garaga/config.toml` and adjust paths if your workspace differs.
4. Run `garaga prove --config garaga/config.toml --generate-cairo contracts/src/generated/garaga_merkle.cairo` to produce verifier code + ABI.
5. Import the generated module inside `contracts/src/sapling_sentinel_verifier.cairo` (already wired to look for `contracts/src/generated/garaga_merkle.cairo`); re-run `scarb build` afterward.

Until the Garaga-generated verifier is checked in, the Cairo module still contains stubs; make sure to regenerate whenever the Noir circuit changes.

## Next Steps

- Integrate Noir + Garaga proof verification inside `contracts/src/sapling_sentinel_verifier.cairo`.
- Flesh out the relayer's lightwalletd client, proof generation, and Starknet invoke logic.
- Add integration tests for root submission + note verification once cryptographic gadgets land.
