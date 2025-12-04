use starknet::ContractAddress;

/// Events emitted by the ZcashBridge
#[derive(Drop, starknet::Event)]
pub struct DepositClaimed {
    pub claimer: ContractAddress,
    pub commitment: felt252,
    pub root: felt252,
    pub amount: u256,
}

#[derive(Drop, starknet::Event)]
pub struct DepositRegistered {
    pub depositor: ContractAddress,
    pub commitment: felt252,
    pub amount: u256,
}

/// Interface for the Sapling Sentinel State contract
#[starknet::interface]
pub trait ISaplingSentinelState<TContractState> {
    fn get_latest_root(self: @TContractState) -> (u64, felt252);
    fn get_root_by_height(self: @TContractState, height: u64) -> Option<felt252>;
    fn verify_note(ref self: TContractState, commitment: felt252, root: felt252, proof_blob: Array<felt252>) -> bool;
}

/// Interface for the ZcashBridge contract
#[starknet::interface]
pub trait IZcashBridge<TContractState> {
    /// Register a pending deposit that will be claimable once proven on Zcash
    fn register_deposit(ref self: TContractState, commitment: felt252, amount: u256);
    
    /// Claim a deposit by proving note inclusion in a verified Sapling root
    fn claim_deposit(ref self: TContractState, commitment: felt252, root: felt252, proof_blob: Array<felt252>) -> bool;
    
    /// Check if a commitment has a pending deposit
    fn get_pending_deposit(self: @TContractState, commitment: felt252) -> (ContractAddress, u256);
    
    /// Check if a commitment has been claimed
    fn is_claimed(self: @TContractState, commitment: felt252) -> bool;
    
    /// Get the Sapling Sentinel contract address
    fn get_sentinel_address(self: @TContractState) -> ContractAddress;
}

#[starknet::contract]
mod ZcashBridge {
    use super::{ISaplingSentinelStateDispatcher, ISaplingSentinelStateDispatcherTrait};
    use super::{DepositClaimed, DepositRegistered};
    use starknet::{ContractAddress, get_caller_address};
    use starknet::storage::{Map, StoragePointerReadAccess, StoragePointerWriteAccess, StorageMapReadAccess, StorageMapWriteAccess};

    #[storage]
    struct Storage {
        /// Address of the Sapling Sentinel State contract
        sentinel_address: ContractAddress,
        /// Mapping from commitment to depositor address
        pending_depositors: Map<felt252, ContractAddress>,
        /// Mapping from commitment to deposit amount
        pending_amounts: Map<felt252, u256>,
        /// Mapping from commitment to claimed status
        claimed: Map<felt252, bool>,
        /// Contract admin
        admin: ContractAddress,
    }

    #[event]
    #[derive(Drop, starknet::Event)]
    pub enum Event {
        DepositClaimed: DepositClaimed,
        DepositRegistered: DepositRegistered,
    }

    #[constructor]
    fn constructor(ref self: ContractState, sentinel_address: ContractAddress, admin: ContractAddress) {
        self.sentinel_address.write(sentinel_address);
        self.admin.write(admin);
    }

    #[abi(embed_v0)]
    impl ZcashBridgeImpl of super::IZcashBridge<ContractState> {
        /// Register a pending deposit
        /// In a real bridge, this would lock tokens on Starknet
        fn register_deposit(ref self: ContractState, commitment: felt252, amount: u256) {
            let caller = get_caller_address();
            
            // Ensure commitment is not already registered or claimed
            let existing_depositor = self.pending_depositors.read(commitment);
            let existing_felt: felt252 = existing_depositor.into();
            assert(existing_felt == 0, 'COMMITMENT_ALREADY_REGISTERED');
            assert(!self.claimed.read(commitment), 'COMMITMENT_ALREADY_CLAIMED');
            
            // Register the deposit
            self.pending_depositors.write(commitment, caller);
            self.pending_amounts.write(commitment, amount);
            
            self.emit(DepositRegistered {
                depositor: caller,
                commitment,
                amount,
            });
        }

        /// Claim a deposit by proving note inclusion
        fn claim_deposit(
            ref self: ContractState,
            commitment: felt252,
            root: felt252,
            proof_blob: Array<felt252>
        ) -> bool {
            let caller = get_caller_address();
            
            // Check deposit exists and not already claimed
            let depositor = self.pending_depositors.read(commitment);
            let depositor_felt: felt252 = depositor.into();
            assert(depositor_felt != 0, 'NO_PENDING_DEPOSIT');
            assert(!self.claimed.read(commitment), 'ALREADY_CLAIMED');
            
            // Verify the note inclusion proof via Sapling Sentinel
            let sentinel = ISaplingSentinelStateDispatcher {
                contract_address: self.sentinel_address.read()
            };
            
            let is_valid = sentinel.verify_note(commitment, root, proof_blob);
            assert(is_valid, 'INVALID_PROOF');
            
            // Mark as claimed
            self.claimed.write(commitment, true);
            let amount = self.pending_amounts.read(commitment);
            
            // In a real bridge, this would transfer tokens to the claimer
            // For demo purposes, we just emit the event
            
            self.emit(DepositClaimed {
                claimer: caller,
                commitment,
                root,
                amount,
            });
            
            true
        }

        fn get_pending_deposit(self: @ContractState, commitment: felt252) -> (ContractAddress, u256) {
            let depositor = self.pending_depositors.read(commitment);
            let amount = self.pending_amounts.read(commitment);
            (depositor, amount)
        }

        fn is_claimed(self: @ContractState, commitment: felt252) -> bool {
            self.claimed.read(commitment)
        }

        fn get_sentinel_address(self: @ContractState) -> ContractAddress {
            self.sentinel_address.read()
        }
    }
}
