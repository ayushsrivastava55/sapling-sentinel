#!/bin/bash
set -e

echo "📍 Act 3: Cryptographic Proof Pipeline"
echo "Entering circuit directory..."
cd circuits/merkle_inclusion

echo ""
echo "📝 Noir circuit files:"
ls -la target/

echo ""
echo "🔐 Generating witness (nargo execute)..."
# Check if nargo is in path, otherwise try typical install location
if command -v nargo &> /dev/null; then
    nargo execute
else
    ~/.nargo/bin/nargo execute
fi

echo ""
echo "🔐 Generating real HONK proof (bb prove)..."
# Check if bb is in path, otherwise try typical install location
if command -v bb &> /dev/null; then
    bb prove -s ultra_honk -b target/merkle_inclusion.json -w target/merkle_inclusion.gz -o target/proof --oracle_hash starknet
else
    ~/.bb/bb prove -s ultra_honk -b target/merkle_inclusion.json -w target/merkle_inclusion.gz -o target/proof --oracle_hash starknet
fi

echo ""
echo "⚡ Converting to Starknet calldata (garaga)..."
garaga calldata --system ultra_starknet_honk --proof target/proof/proof --vk target/vk/vk --public-inputs target/proof/public_inputs --format snforge

echo ""
echo "✅ Proof generation complete!"
