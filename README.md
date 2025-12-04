# Sapling Sentinel

✅ **Deployed on Starknet Sepolia**

A Starknet-native ZK light client for Zcash Sapling roots with **real cryptographic verification** using Garaga's UltraStarknetHonk proof system.

## 🚀 Deployed Contracts (Sepolia Testnet)

| Contract                   | Address                                                              |
| -------------------------- | -------------------------------------------------------------------- |
| **SaplingSentinelState**   | `0x04e6590d5294a35c48231354c3869cf503f45d2db16fbaf9645d1e090943b4b1` |
| **ZcashBridge** (Consumer) | `0x0223ff118005c5f94220d4d7aa1e647aa7319cd9f4b0fc5c222f538e2cb78697` |

**View on Starkscan:**

- [Sentinel Contract](https://sepolia.starkscan.co/contract/0x04e6590d5294a35c48231354c3869cf503f45d2db16fbaf9645d1e090943b4b1)
- [Bridge Contract](https://sepolia.starkscan.co/contract/0x0223ff118005c5f94220d4d7aa1e647aa7319cd9f4b0fc5c222f538e2cb78697)

## Current Status

### ✅ **Working Components**

- **Noir Circuit**: Merkle inclusion proof with 17 public inputs (leaf + 15 path elements + root)
- **Cairo Contracts**: Build successfully with real Garaga HONK verifier
- **Proof Generation**: Working bb prover (v0.87.4-starknet.1) with Starknet-optimized oracle hash
- **Relayer Infrastructure**: Lightwalletd client, proof loading, Starknet client abstraction
- **Build System**: Scarb and Cargo work correctly

### 🔐 **Cryptographic Verification**

The project now uses **genuine cryptographic verification**:

- **Garaga UltraStarknetHonk** verifier generated from the Merkle inclusion circuit
- **Real HONK proofs** generated with bb prover
- **Calldata generation** via garaga CLI for Starknet submission

### ✅ **Completed Features**

- **Contract Deployment**: Both contracts deployed and verified on Sepolia
- **Root Chain Progression**: Successfully tested submit_root with parent validation
- **ZcashBridge Consumer**: Reference bridge contract demonstrating verify_note integration
- **Docker Setup**: docker-compose.yml for local lightwalletd + zcashd

## Architecture

```
Zcash Testnet RPC ──> Relayer ──> SaplingSentinelState (Starknet)
          │                 │             │
          │            Proof Engine       │
          │                 │             ▼
    lightwalletd       Noir/Garaga   Consumer Contracts
```

**Current State**: Contracts deployed on Sepolia, root submissions working, ZcashBridge consumer ready.

## Quick Start Demo

Run the end-to-end demo:

```bash
source .env
./scripts/demo.sh
```

## Lightwalletd Setup (Docker)

Start local Zcash node and lightwalletd:

```bash
docker-compose up -d
```

This starts:

- **zcashd**: Zcash testnet node on port 18232
- **lightwalletd**: gRPC interface on port 9067

## Getting Started

### Prerequisites

- **bb** v0.87.4-starknet.1 (install via `bbup --version 0.87.4-starknet.1`)
- **nargo** v1.0.0-beta.5
- **garaga** v0.18.2
- **scarb** with Cairo 2.11.4
- **Rust** 1.76+

### Cairo Contracts

1. Build contracts:
   ```bash
   cd contracts
   scarb build
   ```

### Proof Generation

1. Generate a proof:

   ```bash
   cd circuits/merkle_inclusion
   nargo execute
   bb prove -s ultra_honk -b target/merkle_inclusion.json -w target/merkle_inclusion.gz -o target/proof --oracle_hash starknet
   ```

2. Generate calldata for Starknet:
   ```bash
   garaga calldata --system ultra_starknet_honk --proof target/proof/proof --vk target/vk/vk --public-inputs target/proof/public_inputs --format snforge
   ```

### Relayer Service

1. Configure endpoints in `relayer/config/relayer.toml`
2. Set environment variables:
   ```bash
   export STARKNET_PRIVATE_KEY=0x...
   export STARKNET_ACCOUNT_ADDRESS=0x...
   export STARKNET_SUBMIT_ROOT_SELECTOR=0x7d4a7172
   ```
3. Run relayer:
   ```bash
   cd relayer
   cargo run -- --config config/relayer.toml run
   ```

### Deployment

1. Fund your Starknet account on Sepolia faucet
2. Deploy contracts:
   ```bash
   source .env
   ./scripts/deploy.sh
   ```
3. Update `.env` and `relayer/config/relayer.toml` with the deployed contract address

### Noir Circuits

1. Compile circuit:
   ```bash
   cd circuits/merkle_inclusion
   nargo compile
   ```

## Contract Functions

### SaplingSentinelState

| Function                                                 | Description                                            |
| -------------------------------------------------------- | ------------------------------------------------------ |
| `get_latest_root()`                                      | Returns (height, root) of latest verified Sapling root |
| `get_root_by_height(height)`                             | Query historical root by block height                  |
| `get_window_size()`                                      | Returns rolling window size (default: 1024)            |
| `submit_root(new_root, parent_root, proof_blob, height)` | Submit new verified root                               |
| `verify_note(commitment, root, proof_blob)`              | Verify note inclusion in a root                        |

### ZcashBridge (Consumer Example)

| Function                                      | Description                        |
| --------------------------------------------- | ---------------------------------- |
| `register_deposit(commitment, amount)`        | Register pending Zcash deposit     |
| `claim_deposit(commitment, root, proof_blob)` | Claim deposit with inclusion proof |
| `get_pending_deposit(commitment)`             | Check pending deposit status       |
| `is_claimed(commitment)`                      | Check if deposit was claimed       |

## Project Structure

```
├── contracts/           # Cairo contracts
│   └── src/
│       ├── sapling_sentinel_state.cairo  # Main state contract
│       ├── zcash_bridge.cairo            # Consumer example
│       └── honk_verifier*.cairo          # Garaga verifier
├── relayer/             # Rust relayer service
├── circuits/            # Noir circuits
├── docker-compose.yml   # Lightwalletd setup
└── scripts/
    └── demo.sh          # End-to-end demo
```

## License

MIT License - see LICENSE file for details.
