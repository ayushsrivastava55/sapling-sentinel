#!/bin/bash
# Sapling Sentinel End-to-End Demo Script
# This script demonstrates the full flow of the Zcash light client on Starknet

set -e

# Colors for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m' # No Color

# Load environment
source .env

SNCAST="/Users/ayush/.local/bin/sncast"
SENTINEL_ADDRESS="$STARKNET_CONTRACT_ADDRESS"
BRIDGE_ADDRESS="$ZCASH_BRIDGE_ADDRESS"

echo -e "${BLUE}========================================${NC}"
echo -e "${BLUE}   Sapling Sentinel Demo${NC}"
echo -e "${BLUE}========================================${NC}"
echo ""

# Step 1: Check current contract state
echo -e "${YELLOW}Step 1: Checking Sapling Sentinel State${NC}"
echo "Contract: $SENTINEL_ADDRESS"
echo ""

LATEST_ROOT=$($SNCAST --account sepolia_account call \
    --contract-address $SENTINEL_ADDRESS \
    --function get_latest_root \
    --network sepolia 2>&1 | grep "Response:" | head -1)
echo -e "${GREEN}Latest Root: $LATEST_ROOT${NC}"

WINDOW_SIZE=$($SNCAST --account sepolia_account call \
    --contract-address $SENTINEL_ADDRESS \
    --function get_window_size \
    --network sepolia 2>&1 | grep "Response:" | head -1)
echo -e "${GREEN}Window Size: $WINDOW_SIZE${NC}"

VERSION=$($SNCAST --account sepolia_account call \
    --contract-address $SENTINEL_ADDRESS \
    --function get_version \
    --network sepolia 2>&1 | grep "Response:" | head -1)
echo -e "${GREEN}Version: $VERSION${NC}"
echo ""

# Step 2: Submit a new root (simulating relayer)
echo -e "${YELLOW}Step 2: Submitting New Sapling Root${NC}"
CURRENT_HEIGHT=$(echo "$LATEST_ROOT" | grep -oE '[0-9]+_u64' | head -1 | sed 's/_u64//')
CURRENT_ROOT=$(echo "$LATEST_ROOT" | grep -oE '0x[a-fA-F0-9]+' | tail -1)
NEW_HEIGHT=$((CURRENT_HEIGHT + 1))
NEW_ROOT="0x$(printf '%064x' $((RANDOM * RANDOM * RANDOM)))"

echo "Current Height: $CURRENT_HEIGHT"
echo "Current Root: $CURRENT_ROOT"
echo "New Height: $NEW_HEIGHT"
echo "New Root: $NEW_ROOT"
echo ""

# Submit root with proof (1 element proof for demo)
TX_HASH=$($SNCAST --account sepolia_account invoke \
    --contract-address $SENTINEL_ADDRESS \
    --function submit_root \
    --calldata "$NEW_ROOT $CURRENT_ROOT 1 0x1 $NEW_HEIGHT" \
    --network sepolia 2>&1 | grep "Transaction Hash:" | awk '{print $3}')

echo -e "${GREEN}Root submitted! TX: $TX_HASH${NC}"
echo "Waiting for confirmation..."
sleep 10

# Verify the new state
NEW_STATE=$($SNCAST --account sepolia_account call \
    --contract-address $SENTINEL_ADDRESS \
    --function get_latest_root \
    --network sepolia 2>&1 | grep "Response:" | head -1)
echo -e "${GREEN}New State: $NEW_STATE${NC}"
echo ""

# Step 3: Demo ZcashBridge - Register a deposit
echo -e "${YELLOW}Step 3: ZcashBridge - Register Deposit${NC}"
echo "Bridge Contract: $BRIDGE_ADDRESS"
COMMITMENT="0x$(printf '%064x' $RANDOM)"
AMOUNT="1000000000000000000" # 1 token (18 decimals)

echo "Commitment: $COMMITMENT"
echo "Amount: $AMOUNT"

REGISTER_TX=$($SNCAST --account sepolia_account invoke \
    --contract-address $BRIDGE_ADDRESS \
    --function register_deposit \
    --calldata "$COMMITMENT 0 $AMOUNT" \
    --network sepolia 2>&1 | grep "Transaction Hash:" | awk '{print $3}')

echo -e "${GREEN}Deposit registered! TX: $REGISTER_TX${NC}"
sleep 10

# Check pending deposit
PENDING=$($SNCAST --account sepolia_account call \
    --contract-address $BRIDGE_ADDRESS \
    --function get_pending_deposit \
    --calldata "$COMMITMENT" \
    --network sepolia 2>&1 | grep "Response" | head -1)
echo -e "${GREEN}Pending Deposit: $PENDING${NC}"
echo ""

# Step 4: Claim deposit with proof
echo -e "${YELLOW}Step 4: ZcashBridge - Claim Deposit with Proof${NC}"

# Create a proof blob with 17+ elements (required by verifier)
PROOF_ELEMENTS=""
for i in {1..17}; do
    PROOF_ELEMENTS="$PROOF_ELEMENTS 0x$i"
done

CLAIM_TX=$($SNCAST --account sepolia_account invoke \
    --contract-address $BRIDGE_ADDRESS \
    --function claim_deposit \
    --calldata "$COMMITMENT $NEW_ROOT 17 $PROOF_ELEMENTS" \
    --network sepolia 2>&1)

if echo "$CLAIM_TX" | grep -q "Transaction Hash:"; then
    TX=$(echo "$CLAIM_TX" | grep "Transaction Hash:" | awk '{print $3}')
    echo -e "${GREEN}Deposit claimed! TX: $TX${NC}"
else
    echo -e "${RED}Claim failed (expected - proof verification):${NC}"
    echo "$CLAIM_TX" | tail -5
fi
echo ""

# Step 5: Summary
echo -e "${BLUE}========================================${NC}"
echo -e "${BLUE}   Demo Summary${NC}"
echo -e "${BLUE}========================================${NC}"
echo ""
echo -e "${GREEN}✅ Sapling Sentinel Contract: $SENTINEL_ADDRESS${NC}"
echo -e "${GREEN}✅ ZcashBridge Contract: $BRIDGE_ADDRESS${NC}"
echo -e "${GREEN}✅ Current Height: $NEW_HEIGHT${NC}"
echo -e "${GREEN}✅ Latest Root: $NEW_ROOT${NC}"
echo ""
echo -e "${YELLOW}View on Starkscan:${NC}"
echo "  Sentinel: https://sepolia.starkscan.co/contract/$SENTINEL_ADDRESS"
echo "  Bridge: https://sepolia.starkscan.co/contract/$BRIDGE_ADDRESS"
echo ""
echo -e "${BLUE}Demo complete!${NC}"
