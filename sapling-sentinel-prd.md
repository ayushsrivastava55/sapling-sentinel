# Sapling Sentinel PRD

## 1. Executive Summary
Sapling Sentinel is a Starknet-native ZK light client for Zcash Sapling that maintains verified note commitment roots and inclusion proofs entirely in Cairo. It enables Starknet contracts to trustlessly react to Zcash shielded payments—unlocking bridges, collateral proofs, and privacy-preserving automations—while showcasing Starknet's recent S-two proving performance gains.

## 2. Problem & Opportunity
- Zcash shielded transactions keep payment metadata private but make it hard for other chains or dapps to verify deposits without trusting centralized relayers.
- The Zypherpunk Starknet track explicitly calls for "a ZK light client for Zcash written in Cairo," creating a clear prize-aligned deliverable.
- Starknet's open-source S-two prover (Nov 3, 2025) drastically lowers proof latency and cost, making on-chain verification of external proofs practical for hackathon demos.

## 3. Goals & Non-Goals
### Goals
1. Maintain a rolling set of verified Sapling note commitment roots (target: last 1,024) within a Cairo contract.
2. Provide a verification API (`verify_note_inclusion`) so Starknet contracts can check shielded notes/nullifiers before minting L2 assets.
3. Deliver a relayer prototype that ingests Zcash testnet blocks, produces succinct proofs, and submits them to Starknet automatically.
4. Document how the same Cairo components can deploy on Ztarknet (build-once, deploy-twice).

### Non-Goals
- Implementing full Zcash consensus (Equihash, difficulty adjustments) on-chain.
- Handling fiat ramps, taxation, or compliance modules.
- Building a production bridge UI—focus is on the light client primitive and simple reference flows.

## 4. Target Users & Personas
1. **Bridge Builders** – Starknet teams who want to mint synthetic ZEC or wrap shielded positions once deposits are confirmed.
2. **Protocol Engineers** – Developers needing verifiable Zcash events (e.g., DAO payouts, collateral checks).
3. **Hackathon Peers** – Other Zypherpunk teams who can plug Sapling Sentinel into their privacy apps instead of re-implementing light-client logic.

## 5. Key User Stories
- As a bridge engineer, I query Sapling Sentinel with a note commitment and nullifier to see if a Zcash deposit is confirmed before releasing L2 tokens.
- As a protocol dev, I subscribe to Starknet events emitted when new Sapling roots arrive so I can trigger workflows.
- As the relayer operator, I can restart the service without losing sync thanks to persisted checkpoints.

## 6. Solution Overview
1. **State Contract (`SaplingSentinelState`)** stores rolling Sapling roots, block heights, and anchor metadata.
2. **Proof Verifier (`SaplingSentinelVerifier`)** validates succinct proofs that a submitted root extends a prior canonical root and that an inclusion proof for a note is valid.
3. **Relayer Service** parses Zcash blocks via lightwalletd, generates proofs (using Noir/Starky or Groth16 wrappers), and submits calldata to Starknet with retries.
4. **Developer SDK** offers Cairo and TypeScript helpers for consuming contract data.

## 7. Architecture Diagram (Text)
```
Zcash Testnet RPC ──> Relayer ──> SaplingSentinelState (Starknet)
          │                 │             │
          │            Proof Engine       │
          │                 │             ▼
    lightwalletd       Noir/Starky   Consumer Contracts
```

## 8. Component Requirements
### 8.1 SaplingSentinelState (Cairo 1)
- Storage layout: ring buffer of roots, mapping of block height → root hash, last processed height, nullifier set (optional for MVP).
- Functions:
  - `submit_root(new_root, parent_root, proof_blob)`
  - `verify_note(commitment, merkle_path, root_index)`
  - `get_root(window_index)`
- Emits events on successful updates for downstream indexing.

### 8.2 SaplingSentinelVerifier
- Integrates with Garaga or Starknet's built-in verifier hints to check proofs.
- Supports two proof types: (1) root continuity proof, (2) note inclusion proof.
- Gas target: ≤ 500k steps per verification on Starknet testnet.

### 8.3 Relayer Service
- Language: Rust (preferred) leveraging async runtime; TypeScript fallback.
- Responsibilities: block ingestion from lightwalletd, proof generation via Noir/Starky, transaction submission through `sncast`, persistence of checkpoints (e.g., SQLite).
- Observability: structured logs, optional Prometheus metrics.

### 8.4 Developer SDK & CLI
- Cairo helper library that other contracts import.
- CLI command `sapling-sentinel sync` for local testing.

## 9. Data & Protocol Flow
1. Relayer fetches Zcash block headers + Sapling note commitment tree diff from lightwalletd.
2. Using stored parent root, relayer constructs a proof that new root extends chain (leveraging Zcash Sapling constraints described in the Zebra light-client spec).
3. Relayer sends Starknet transaction with `new_root`, `parent_root`, `proof_blob`, and metadata (height, timestamp).
4. Contract verifies proof, updates ring buffer, emits `RootUpdated` event.
5. Consumer contract calls `verify_note` with merkle path and receives boolean result plus canonical root reference.

## 10. Functional Requirements
- Support Zcash testnet (MVP) with ability to switch to mainnet by swapping lightwalletd endpoints.
- Maintain at least 1,024 historical roots; allow pruning older entries beyond that window.
- Provide `view` function returning latest height + root + timestamp.
- Include sample consumer contract demonstrating cross-chain deposit release.

## 11. Non-Functional Requirements
- **Performance**: new roots should post to Starknet within 60 seconds of finalizing on Zcash testnet (leveraging S-two prover latency improvements).
- **Reliability**: relayer restarts without reprocessing from genesis; contract prevents duplicate submissions via height tracking.
- **Security**: proofs must refer to known parent root to avoid forks; optional admin guardian can pause updates if proof system compromised.
- **Developer Experience**: repo includes scripts for running local stack (lightwalletd docker, relayer, contracts, tests).

## 12. Success Metrics
- Demo: live CLI showing Zcash block height X mirrored on Starknet within <1 minute.
- Verification gas benchmark recorded and shared (<0.05 USD per proof on testnet values).
- At least one reference integration (e.g., mock bridge) consuming `verify_note`.
- Documentation + video walkthrough submitted with hackathon entry.

## 13. Delivery Timeline (10-Day Sprint)
1. **Day 1** – Finalize protocol spec mapping, set up tooling (Starknet Foundry, lightwalletd, Noir/Garaga).
2. **Day 2** – Implement Cairo storage skeleton + events.
3. **Day 3** – Integrate Poseidon/Merkle gadgets; write unit tests.
4. **Day 4** – Build initial relayer fetching blocks + storing checkpoints.
5. **Day 5** – Implement proof generation path (Noir/Starky or Groth16 wrapper).
6. **Day 6** – Wire relayer to Starknet contract, deploy on testnet.
7. **Day 7** – Develop `verify_note` API + consumer demo contract.
8. **Day 8** – Add SDK/CLI, documentation, and dashboards.
9. **Day 9** – End-to-end testing, gas benchmarking, failure injection.
10. **Day 10** – Record demo, prepare submission materials and referral doc.

## 14. Risks & Mitigations
- **Cryptography Port Complexity** – Start with inclusion proofs (no spend validation) and extend later; lean on Zebra light-client spec for constraints.
- **Proof Size/Gas** – Benchmark early, consider batching updates (e.g., every N blocks) if gas exceeds limits.
- **Data Availability** – Mirror lightwalletd locally or cache responses to avoid rate limits.
- **Time Constraints** – Freeze scope once root updates + note verification path works; SDK/UI polish is secondary.

## 15. Dependencies & Reference Materials
| Need | Resource |
| --- | --- |
| Starknet protocol, Cairo tooling, S-two context | Starknet docs hub; S-two mainnet announcement; S-two deep-dive blog; Poseidon hash doc |
| Zcash Sapling specs & light-client guidance | Zebra light-client spec; Zcash protocol documentation; Zcash shielded adoption stats |
| Tooling for relayer & provers | lightwalletd repo; Noir docs; Garaga blog/tutorial; Starknet Foundry install guide |
| Ecosystem alignment & narrative | Zypherpunk Starknet track announcement |

(See accompanying resource file for direct links.)

## 16. Demo & Submission Checklist
- Contracts + verifier deployed on Starknet testnet with addresses documented.
- Relayer instructions + Docker compose for lightwalletd.
- Reference consumer contract + transcript showing deposit verification triggering L2 action.
- Slide deck page highlighting how Sapling Sentinel unlocks future bridges and can be redeployed to Ztarknet with minimal changes.
