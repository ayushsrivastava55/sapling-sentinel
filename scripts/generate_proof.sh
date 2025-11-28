#!/bin/bash

# Proof generation script for Sapling Sentinel Merkle circuit
# Generates HONK proofs compatible with existing verifier infrastructure

set -e

echo "=== Sapling Sentinel Proof Generation ==="

# Navigate to circuit directory
cd circuits/merkle_inclusion

echo "1. Compiling Noir circuit..."
nargo compile

echo "2. Generating witness for test case..."
# Create a test Prover.toml for witness generation
cat > Prover.toml << EOF
leaf = "100"
path_0 = "200"
path_1 = "0"
path_2 = "0"
path_3 = "0"
path_4 = "0"
path_5 = "0"
path_6 = "0"
path_7 = "0"
path_8 = "0"
path_9 = "0"
path_10 = "0"
path_11 = "0"
path_12 = "0"
path_13 = "0"
path_14 = "0"
root = "0x1b3f4b1a83092a13d8d1a59f7acb62aba15e7002f4440f2275edb99ebbc2305f"
indices = "0"
path_len = "1"
EOF

echo "3. Generating proof..."
# Generate proof using bb (current version)
bb prove -b ./target/merkle_inclusion.json -w Prover.toml -o ./target/proof

echo "4. Converting proof to Cairo format..."
# Convert binary proof to hex for Starknet integration
if [ -f "./target/proof" ]; then
    xxd -p ./target/proof | tr -d '\n' > ./target/proof.hex
    echo "Proof generated: $(cat ./target/proof.hex)"
else
    echo "Proof generation failed"
    exit 1
fi

echo "5. Testing proof verification..."
# Test with bb verify
bb verify -b ./target/merkle_inclusion.json -p ./target/proof

echo "=== Proof Generation Complete ==="
echo "Proof file: ./target/proof"
echo "Proof hex: ./target/proof.hex"
echo ""
echo "Next steps:"
echo "1. Convert proof to HONK format expected by contracts"
echo "2. Update relayer to generate proofs for real Zcash data"
echo "3. Test end-to-end integration with Starknet"
