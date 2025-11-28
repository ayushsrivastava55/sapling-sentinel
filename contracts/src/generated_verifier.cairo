use core::array::ArrayTrait;

// ⚠️  SECURITY WARNING: INSECURE DEVELOPMENT STUB ⚠️
// This verifier provides ZERO cryptographic security.
// Any attacker can craft fake arrays to pass these checks.
// DO NOT USE IN PRODUCTION.
// 
// TODO: Replace with actual Garaga-generated verifier.
// Blocked by bb version incompatibility (needs 0.87.4-starknet.1, have d70d198)

pub fn verify_root_update(new_root: felt252, parent_root: felt252, proof_blob: @Array<felt252>) -> bool {
    // INSECURE: Only validates basic structure
    if proof_blob.len() == 0 {
        return false;
    }
    
    // For genesis block, parent_root should be 0
    if parent_root == 0 {
        return new_root != 0;
    }
    
    // INSECURE: Any attacker can pass these checks
    new_root != 0 && parent_root != 0 && new_root != parent_root
}

pub fn verify_note_inclusion(commitment: felt252, root: felt252, proof_blob: @Array<felt252>) -> bool {
    // INSECURE: Only validates array length, not cryptographic proof
    if proof_blob.len() < 17 {
        return false;
    }
    
    if commitment == 0 || root == 0 {
        return false;
    }
    
    // INSECURE: Any 17+ element array with non-zero root passes
    proof_blob.len() >= 17 && root != 0
}
