use core::array::ArrayTrait;
use crate::generated_verifier;

pub fn verifier_is_insecure() -> bool {
    generated_verifier::is_insecure_stub()
}

pub fn verify_root_update(new_root: felt252, parent_root: felt252, proof_blob: @Array<felt252>) -> bool {
    generated_verifier::verify_root_update(new_root, parent_root, proof_blob)
}

pub fn verify_note_inclusion(commitment: felt252, root: felt252, proof_blob: @Array<felt252>) -> bool {
    generated_verifier::verify_note_inclusion(commitment, root, proof_blob)
}
