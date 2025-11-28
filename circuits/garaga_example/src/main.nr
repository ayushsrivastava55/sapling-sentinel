use dep::poseidon::poseidon::bn254;

fn cheap_hash(left: Field, right: Field) -> Field {
    bn254::hash_2([left, right])
}

fn main(leaf: Field, sibling: Field, is_right: bool, root: pub Field) {
    let parent = if is_right { cheap_hash(sibling, leaf) } else { cheap_hash(leaf, sibling) };
    assert(parent == root);
}

#[test]
fn test_left_branch() {
    let leaf = 3;
    let sibling = 5;
    let expected = cheap_hash(leaf, sibling);
    main(leaf, sibling, false, expected);
}

#[test]
fn test_right_branch() {
    let leaf = 3;
    let sibling = 5;
    let expected = cheap_hash(sibling, leaf);
    main(leaf, sibling, true, expected);
}
