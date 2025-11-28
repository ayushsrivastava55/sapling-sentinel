// Merkle Tree Inclusion Proof (Pedersen-based)
// Adapted to work with existing HONK verifier (17 public inputs)

use std::hash::pedersen_hash;

fn hash_pair(left: Field, right: Field) -> Field {
    pedersen_hash([left, right])
}

// Main function with 17 public inputs to match existing verifier
fn main(
    // Public inputs (17 total to match HONK verifier)
    leaf: Field,
    path_0: Field,
    path_1: Field, 
    path_2: Field,
    path_3: Field,
    path_4: Field,
    path_5: Field,
    path_6: Field,
    path_7: Field,
    path_8: Field,
    path_9: Field,
    path_10: Field,
    path_11: Field,
    path_12: Field,
    path_13: Field,
    path_14: Field,
    root: pub Field,
    // Private inputs
    indices: u32,
    path_len: u32,
) {
    // Reconstruct path array from individual inputs
    let path: [Field; 32] = [
        path_0, path_1, path_2, path_3, path_4, path_5, path_6, path_7,
        path_8, path_9, path_10, path_11, path_12, path_13, path_14, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0
    ];
    
    let computed_root = compute_merkle_root(leaf, path, indices, path_len);
    assert(computed_root == root);
}

fn compute_merkle_root(leaf: Field, path: [Field; 32], indices: u32, path_len: u32) -> Field {
    let mut current = leaf;

    for i in 0..32 {
        let idx: u32 = i;
        let sibling = path[idx];
        let shifted = indices >> (idx as u8);
        let bit = (shifted & 1) as u1;
        let left = if bit == 1 { sibling } else { current };
        let right = if bit == 1 { current } else { sibling };
        let hashed = hash_pair(left, right);
        let use_level = if idx < path_len { 1 } else { 0 };
        current = if use_level == 1 { hashed } else { current };
    }

    current
}

#[test]
fn test_compute_simple_root() {
    let leaf0 = 100;
    let leaf1 = 200;
    let root = hash_pair(leaf0, leaf1);
    std::println(f"Simple root (100, 200): {root}");
}

#[test]
fn test_merkle_proof_left() {
    let leaf0 = 100;
    let leaf1 = 200;
    let leaf2 = 300;
    let leaf3 = 400;

    let h1 = hash_pair(leaf0, leaf1);
    let h2 = hash_pair(leaf2, leaf3);
    let root = hash_pair(h1, h2);

    let mut path: [Field; 32] = [0; 32];
    path[0] = leaf1;
    path[1] = h2;
    let indices: u32 = 0;

    let computed = compute_merkle_root(leaf0, path, indices, 2);
    assert(computed == root);
}

#[test]
fn test_merkle_proof_right() {
    let leaf0 = 100;
    let leaf1 = 200;
    let leaf2 = 300;
    let leaf3 = 400;

    let h1 = hash_pair(leaf0, leaf1);
    let h2 = hash_pair(leaf2, leaf3);
    let root = hash_pair(h1, h2);

    let mut path: [Field; 32] = [0; 32];
    path[0] = leaf2;
    path[1] = h1;
    let indices: u32 = 3; // 11 -> right-right

    let computed = compute_merkle_root(leaf3, path, indices, 2);
    assert(computed == root);
}
