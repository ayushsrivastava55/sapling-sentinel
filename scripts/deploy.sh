#!/bin/bash
# Deploy Sapling Sentinel contracts to Starknet Sepolia

set -e

# Configuration
SCRIPT_DIR="$(dirname "$0")"
PROJECT_ROOT="$(cd "$SCRIPT_DIR/.." && pwd)"
STARKLI="$HOME/.starkli/bin/starkli"
RPC_URL="https://starknet-sepolia.g.alchemy.com/v2/EPijopDlSNcRuk_nI1d3U"
KEYSTORE="$PROJECT_ROOT/keystore.json"
ACCOUNT="$PROJECT_ROOT/account.json"
CONTRACT_NAME="sapling_sentinel_state_SaplingSentinelState"

# Get admin address from account.json
ADMIN_ADDRESS=$(grep -o '"address": *"[^"]*"' "$ACCOUNT" | head -1 | sed 's/"address": *"\([^"]*\)"/\1/')

echo "=== Sapling Sentinel Deployment ==="
echo "RPC: $RPC_URL"
echo "Admin: $ADMIN_ADDRESS"

# Build contracts
echo ""
echo "Building contracts..."
cd "$PROJECT_ROOT/contracts"
scarb build

# Declare the contract class
echo ""
echo "Declaring contract class..."
echo "Enter keystore password when prompted..."

# Use --casm-file to provide pre-compiled CASM to avoid hash mismatch
CLASS_HASH=$($STARKLI declare \
    --rpc "$RPC_URL" \
    --keystore "$KEYSTORE" \
    --account "$ACCOUNT" \
    --casm-file "target/dev/${CONTRACT_NAME}.compiled_contract_class.json" \
    "target/dev/${CONTRACT_NAME}.contract_class.json" \
    2>&1 | tee /dev/stderr | grep -oE '0x[a-fA-F0-9]{64}' | head -1)

echo "Class hash: $CLASS_HASH"

# Deploy the contract
echo ""
echo "Deploying contract..."
echo "Enter keystore password when prompted..."
# Constructor args: admin (felt252), window_size (Option<u64>)
# Option::None is represented as [0] in calldata
CONTRACT_ADDRESS=$($STARKLI deploy \
    --rpc "$RPC_URL" \
    --keystore "$KEYSTORE" \
    --account "$ACCOUNT" \
    "$CLASS_HASH" \
    "$ADMIN_ADDRESS" \
    0 \
    2>&1 | tee /dev/stderr | grep -oE '0x[a-fA-F0-9]{64}' | tail -1)

echo ""
echo "=== Deployment Complete ==="
echo "Contract Address: $CONTRACT_ADDRESS"
echo ""
echo "Update your .env file with:"
echo "STARKNET_CONTRACT_ADDRESS=$CONTRACT_ADDRESS"
echo ""
echo "Update relayer/config/relayer.toml with:"
echo "contract_address = \"$CONTRACT_ADDRESS\""
