use std::hash::pedersen_hash;

fn main() -> pub Field {
    let leaf0 = 100;
    let leaf1 = 200;
    pedersen_hash([leaf0, leaf1])
}

#[test]
fn test_compute() {
    let root = main();
    std::println(root);
}
