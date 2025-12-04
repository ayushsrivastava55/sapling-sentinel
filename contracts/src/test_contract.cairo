#[starknet::interface]
pub trait ITestContract<TContractState> {
    fn get_value(self: @TContractState) -> u64;
    fn set_value(ref self: TContractState, value: u64);
}

#[starknet::contract]
mod TestContract {
    #[storage]
    struct Storage {
        value: u64,
    }

    #[constructor]
    fn constructor(ref self: ContractState, initial_value: u64) {
        self.value.write(initial_value);
    }

    #[external(v0)]
    impl TestContractImpl of super::ITestContract<ContractState> {
        fn get_value(self: @ContractState) -> u64 {
            self.value.read()
        }

        fn set_value(ref self: ContractState, value: u64) {
            self.value.write(value);
        }
    }
}
