use starknet::ContractAddress;

use crate::events::{RootUpdated, NoteVerified};
use crate::storage::RootMetadata;
use crate::sapling_sentinel_verifier;
use core::array::ArrayTrait;

const DEFAULT_WINDOW_SIZE: u64 = 1025_u64;

// Force fresh declare - Wed Dec 4 12:16:30 UTC 2025
#[starknet::interface]
pub trait ISaplingSentinelState<TContractState> {
    fn get_latest_root(self: @TContractState) -> (u64, felt252);
    fn get_root_by_height(self: @TContractState, height: u64) -> Option<felt252>;
    fn get_window_size(self: @TContractState) -> u64;
    fn submit_root(ref self: TContractState, new_root: felt252, parent_root: felt252, proof_blob: Array<felt252>, z_height: u64);
    fn verify_note(ref self: TContractState, commitment: felt252, root: felt252, proof_blob: Array<felt252>) -> bool;
    fn set_admin(ref self: TContractState, new_admin: felt252);
    fn get_version(self: @TContractState) -> u64;
}

#[starknet::contract]
mod SaplingSentinelState {
    use super::{RootMetadata, RootUpdated, NoteVerified, DEFAULT_WINDOW_SIZE};
    use starknet::storage::{Map, StoragePointerReadAccess, StoragePointerWriteAccess, StorageMapReadAccess, StorageMapWriteAccess};
    use starknet::get_block_timestamp;
    use core::array::ArrayTrait;

    #[storage]
    struct Storage {
        latest_height: u64,
        latest_root: felt252,
        window_size: u64,
        roots: Map<u64, RootMetadata>,
        admin: felt252,
    }

    #[event]
    #[derive(Drop, starknet::Event)]
    pub enum Event {
        RootUpdated: RootUpdated,
        NoteVerified: NoteVerified,
    }

    #[constructor]
    fn constructor(ref self: ContractState, admin: felt252, window_size: u64) {
        self.window_size.write(window_size);
        self.latest_height.write(0);
        self.latest_root.write(0);
        self.admin.write(admin);
    }

    #[abi(embed_v0)]
    impl SaplingSentinelStateImpl of super::ISaplingSentinelState<ContractState> {
        fn get_latest_root(self: @ContractState) -> (u64, felt252) {
            (self.latest_height.read(), self.latest_root.read())
        }

        fn get_root_by_height(self: @ContractState, height: u64) -> Option<felt252> {
            let meta = self.roots.read(height);
            if meta.height == height {
                Option::Some(meta.root)
            } else {
                Option::None
            }
        }

        fn get_window_size(self: @ContractState) -> u64 {
            self.window_size.read()
        }

        fn submit_root(ref self: ContractState, new_root: felt252, parent_root: felt252, proof_blob: Array<felt252>, z_height: u64) {
            // Security guard: Ensure we're using real cryptographic verification
            assert(!super::sapling_sentinel_verifier::verifier_is_insecure(), 'INSECURE_VERIFIER_STUB');
            
            let caller: felt252 = starknet::get_caller_address().into();
            assert(self.admin.read() == caller, 'NOT_AUTHORIZED');

            let latest_height = self.latest_height.read();
            let latest_root = self.latest_root.read();

            assert(z_height > latest_height, 'HEIGHT_REGRESSION');

            if latest_height != 0 {
                assert(parent_root == latest_root, 'PARENT_MISMATCH');
            } else {
                assert(parent_root == 0, 'INVALID_GENESIS_PARENT');
            }

            assert(!super::sapling_sentinel_verifier::verifier_is_insecure(), 'INSECURE_VERIFIER_STUB');
            let ok = super::sapling_sentinel_verifier::verify_root_update(new_root, parent_root, @proof_blob);
            assert(ok, 'PROOF_INVALID');

            self.latest_height.write(z_height);
            self.latest_root.write(new_root);

            let timestamp = get_block_timestamp();
            let meta = RootMetadata { root: new_root, height: z_height, timestamp };
            self.roots.write(z_height, meta);

            self.emit(RootUpdated { height: z_height, new_root, parent_root });
        }

        fn verify_note(ref self: ContractState, commitment: felt252, root: felt252, proof_blob: Array<felt252>) -> bool {
            assert(!super::sapling_sentinel_verifier::verifier_is_insecure(), 'INSECURE_VERIFIER_STUB');
            let ok = super::sapling_sentinel_verifier::verify_note_inclusion(commitment, root, @proof_blob);
            self.emit(NoteVerified { commitment, root, valid: ok });
            ok
        }

        fn set_admin(ref self: ContractState, new_admin: felt252) {
            let caller: felt252 = starknet::get_caller_address().into();
            assert(self.admin.read() == caller, 'NOT_AUTHORIZED');
            self.admin.write(new_admin);
        }

        fn get_version(self: @ContractState) -> u64 {
            1_u64
        }
    }
}

#[cfg(test)]
mod tests {
    use super::{SaplingSentinelState, ISaplingSentinelStateDispatcher, ISaplingSentinelStateDispatcherTrait, DEFAULT_WINDOW_SIZE};
    use starknet::{ContractAddress, contract_address_const};
    use starknet::testing::{set_caller_address, set_contract_address};
    use snforge_std::{declare, ContractClassTrait};

    const ADMIN_FELT: felt252 = 1;

    fn deploy_contract() -> (ISaplingSentinelStateDispatcher, ContractAddress) {
        let contract = declare("SaplingSentinelState").unwrap();
        let mut calldata = array![ADMIN_FELT];
        let (contract_address, _) = contract.deploy(@calldata).unwrap();
        (ISaplingSentinelStateDispatcher { contract_address }, contract_address)
    }

    #[test]
    fn test_window_size_defaults() {
        let (dispatcher, _) = deploy_contract();
        let size = dispatcher.get_window_size();
        assert(size == DEFAULT_WINDOW_SIZE, 'window mismatch');
    }

    #[test]
    fn test_submit_root_updates_latest() {
        let (dispatcher, addr) = deploy_contract();
        set_contract_address(contract_address_const::<1>());
        let mut proof = array![3];
        dispatcher.submit_root(2, 0, proof, 1);
        let (height, root) = dispatcher.get_latest_root();
        assert(height == 1, 'height did not update');
        assert(root == 2, 'root did not update');
    }
}
