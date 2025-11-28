use starknet::Event;

#[derive(Drop, starknet::Event)]
pub enum SaplingSentinelEvent {
    RootUpdated: RootUpdated,
    NoteVerified: NoteVerified,
}

#[derive(Drop, starknet::Event)]
pub struct RootUpdated {
    pub height: u64,
    pub new_root: felt252,
    pub parent_root: felt252,
}

#[derive(Drop, starknet::Event)]
pub struct NoteVerified {
    pub commitment: felt252,
    pub root: felt252,
    pub valid: bool,
}
