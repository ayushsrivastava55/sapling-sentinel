#!/bin/bash
# Deploy minimal test contract to Starknet Sepolia

set -e

# Configuration
SCRIPT_DIR="$(dirname "$0")"
PROJECT_ROOT="$(cd "$SCRIPT_DIR/.." && pwd)"
STARKLI="$HOME/.starkli/bin/starkli"
RPC_URL="https://starknet-sepolia.g.alchemy.com/v2/EPijopDlSNcRuk_nI1d3U"
KEYSTORE="$PROJECT_ROOT/keystore.json"
ACCOUNT="$PROJECT_ROOT/account.json"
CONTRACT_NAME="test_contract_SaplingSentinelState"

# Get admin address from account.json
ADMIN_ADDRESS=$(grep -o '"address": *"[^"]*"' "$ACCOUNT" | head -1 | sed 's/"address": *"\([^"]*\)"/\1/')

echo "=== Test Contract Deployment ==="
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

CLASS_HASH=$($STARKLI declare \
    --rpc "$RPC_URL" \
    --keystore "$KEYSTORE" \
    --account "$ACCOUNT" \
    "target/dev/${CONTRACT_NAME}.contract_class.json" \
    2>&1 | tee /dev/stderr | grep -oE '0x[a-fA-F0-9]{64}' | head -1)

echo "Class hash: $CLASS_HASH"

# Deploy the contract
echo ""
echo "Deploying contract..."
echo "Enter keystore password when prompted..."
# Constructor args: initial_value (u64)
CONTRACT_ADDRESS=$($STARKLI deploy \
    --rpc "$RPC_URL" \
    --keystore "$KEYSTORE" \
    --account "$ACCOUNT" \
    "$CLASS_HASH" \
    42 \
    2>&1 | tee /dev/stderr | grep -oE '0x[a-fA-F0-9]{64}' | tail -1)

echo ""
echo "=== Test Deployment Complete ==="
echo "Contract Address: $CONTRACT_ADDRESS"
echo ""
echo "Test with:"
echo "~/.starkli/bin/starkli call $CONTRACT_ADDRESS get_value --rpc $RPC_URL"
