///|
/// Whitebox tests for internal helpers.

///|
test "tokens collapses repeated spaces" {
  assert_eq(tokens("  Alice   10  Alice,Bob "), ["Alice", "10", "Alice,Bob"])
  assert_eq(tokens("").length(), 0)
}

///|
test "index_of finds people in first-appearance order" {
  let balances : Array[Balance] = [
    { name: "Alice", cents: 1, },
    { name: "Bob", cents: -1, },
  ]
  assert_eq(index_of(balances, "Bob"), 1)
  assert_eq(index_of(balances, "Carol"), -1)
}

///|
test "parse_weight accepts positive integers only" {
  assert_eq(parse_weight("3"), Ok(3))
  assert_true(
    match parse_weight("0") {
      Err(_) => true
      Ok(_) => false
    },
  )
  assert_true(
    match parse_weight("x") {
      Err(_) => true
      Ok(_) => false
    },
  )
}
