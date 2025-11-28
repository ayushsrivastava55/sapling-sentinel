use starknet::storage::Map;

#[derive(Drop, Serde, starknet::Store)]
pub struct RootMetadata {
    pub root: felt252,
    pub height: u64,
    pub timestamp: u64,
}
