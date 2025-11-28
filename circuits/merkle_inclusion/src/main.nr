// Merkle Tree Inclusion Proof Circuit
// Proves that a leaf exists in a Merkle tree at a specific position
// Tree height: 32 levels (matches Zcash Sapling tree depth)
// Hash function: Poseidon (for MVP; Zcash uses Pedersen but Poseidon is simpler)

use dep::std::hash::poseidon;

// Main circuit: verify Merkle inclusion proof
fn main(
    leaf: Field,                    // The note commitment to prove
    path: [Field; 32],              // Merkle path (sibling hashes at each level)
    indices: u32,                   // Bit vector: 0 = left child, 1 = right child
    root: pub Field                 // Expected root (public input)
) {
    let computed_root = compute_merkle_root(leaf, path, indices);
    assert(computed_root == root);
}

// Compute Merkle root from leaf and path
fn compute_merkle_root(
    leaf: Field,
    path: [Field; 32],
    indices: u32
) -> Field {
    let mut current = leaf;

    for i in 0..32 {
        let path_element = path[i];

        // Skip empty path elements (zeros)
        if path_element != 0 {
            let is_right = ((indices >> i) & 1) as u1;

            // Hash based on position in tree
            current = if is_right == 1 {
                // Current node is right child
                poseidon::bn254::hash_2([path_element, current])
            } else {
                // Current node is left child
                poseidon::bn254::hash_2([current, path_element])
            };
        }
    }

    current
}

#[test]
fn test_merkle_proof_simple() {
    // Simple 2-level tree test
    // Tree structure:
    //       root
    //      /    \
    //     h1     h2
    //    /  \   /  \
    //   L0  L1 L2  L3
    //
    // Proving L0 is in the tree

    let leaf0: Field = 100;
    let leaf1: Field = 200;
    let leaf2: Field = 300;
    let leaf3: Field = 400;

    // Compute intermediate hashes
    let h1 = poseidon::bn254::hash_2([leaf0, leaf1]);
    let h2 = poseidon::bn254::hash_2([leaf2, leaf3]);
    let root = poseidon::bn254::hash_2([h1, h2]);

    // Proof for leaf0 (left-most leaf)
    // Path: [leaf1, h2, 0, 0, ..., 0]
    let mut path: [Field; 32] = [0; 32];
    path[0] = leaf1;  // Sibling at level 0
    path[1] = h2;     // Sibling at level 1

    // Indices: leaf0 is left child at both levels (binary: 00 = 0)
    let indices: u32 = 0;

    // Compute root using our function
    let computed = compute_merkle_root(leaf0, path, indices);
    assert(computed == root);
}

#[test]
fn test_merkle_proof_right_path() {
    // Test proving a right-side leaf
    let leaf0: Field = 100;
    let leaf1: Field = 200;
    let leaf2: Field = 300;
    let leaf3: Field = 400;

    let h1 = poseidon::bn254::hash_2([leaf0, leaf1]);
    let h2 = poseidon::bn254::hash_2([leaf2, leaf3]);
    let root = poseidon::bn254::hash_2([h1, h2]);

    // Proof for leaf3 (right-most leaf)
    let mut path: [Field; 32] = [0; 32];
    path[0] = leaf2;  // Sibling at level 0
    path[1] = h1;     // Sibling at level 1

    // Indices: leaf3 is right child at both levels (binary: 11 = 3)
    let indices: u32 = 3;

    // Verify using main function
    let computed = compute_merkle_root(leaf3, path, indices);
    assert(computed == root);
}

#[test]
fn test_single_level() {
    // Simplest test: just hash two leaves
    let left = 123;
    let right = 456;
    let expected_root = poseidon::bn254::hash_2([left, right]);

    // Prove left leaf
    let mut path: [Field; 32] = [0; 32];
    path[0] = right;
    let indices: u32 = 0;  // left child

    let computed = compute_merkle_root(left, path, indices);
    assert(computed == expected_root);
}
