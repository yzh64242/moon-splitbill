///|
/// Blackbox tests for the public API of moon-splitbill.

///|
test "parse_money accepts plain decimals" {
  assert_eq(@moon-splitbill.parse_money("120"), Ok(12000))
  assert_eq(@moon-splitbill.parse_money("120.5"), Ok(12050))
  assert_eq(@moon-splitbill.parse_money("120.50"), Ok(12050))
  assert_eq(@moon-splitbill.parse_money("0.01"), Ok(1))
  assert_eq(@moon-splitbill.parse_money(" 9.99 "), Ok(999))
}

///|
test "parse_money is exact where floats are not" {
  let a = @moon-splitbill.parse_money("0.1").unwrap_or(0)
  let b = @moon-splitbill.parse_money("0.2").unwrap_or(0)
  assert_eq(a + b, 30)
}

///|
test "parse_money rejects malformed amounts" {
  for bad in ["", "abc", "-5", "1.234", "12.", ".5", "1,000", "1.2.3", "+5"] {
    assert_true(
      match @moon-splitbill.parse_money(bad) {
        Err(_) => true
        Ok(_) => false
      },
    )
  }
}

///|
test "format_money renders two decimal places" {
  assert_eq(@moon-splitbill.format_money(12050), "120.50")
  assert_eq(@moon-splitbill.format_money(1), "0.01")
  assert_eq(@moon-splitbill.format_money(0), "0.00")
  assert_eq(@moon-splitbill.format_money(-505), "-5.05")
  assert_eq(@moon-splitbill.format_money(-100), "-1.00")
}

///|
test "split_amount equal split distributes leftover cents first" {
  let shares : Array[@moon-splitbill.Share] = [
    { name: "Alice", weight: 1, },
    { name: "Bob", weight: 1, },
    { name: "Carol", weight: 1, },
  ]
  assert_eq(
    @moon-splitbill.split_amount(10000, shares),
    Ok([
      { name: "Alice", cents: 3334, },
      { name: "Bob", cents: 3333, },
      { name: "Carol", cents: 3333, },
    ]),
  )
}

///|
test "split_amount honours weights and stays exact" {
  let shares : Array[@moon-splitbill.Share] = [
    { name: "Alice", weight: 2, },
    { name: "Bob", weight: 1, },
    { name: "Carol", weight: 1, },
  ]
  assert_eq(
    @moon-splitbill.split_amount(10001, shares),
    Ok([
      { name: "Alice", cents: 5001, },
      { name: "Bob", cents: 2500, },
      { name: "Carol", cents: 2500, },
    ]),
  )
}

///|
test "split_amount rejects bad input" {
  assert_true(
    match @moon-splitbill.split_amount(100, []) {
      Err(_) => true
      Ok(_) => false
    },
  )
  assert_true(
    match @moon-splitbill.split_amount(-1, [{ name: "A", weight: 1, }]) {
      Err(_) => true
      Ok(_) => false
    },
  )
  assert_true(
    match @moon-splitbill.split_amount(100, [{ name: "A", weight: 0, }]) {
      Err(_) => true
      Ok(_) => false
    },
  )
}

///|
test "compute_balances nets payer against participants" {
  let expenses = [
    @moon-splitbill.equal_expense(
      "Alice",
      12050,
      ["Alice", "Bob", "Carol"],
      "dinner",
    ),
    @moon-splitbill.equal_expense(
      "Bob",
      6000,
      ["Alice", "Bob", "Carol"],
      "taxi",
    ),
  ]
  let balances = match @moon-splitbill.compute_balances(expenses) {
    Ok(value) => value
    Err(_) => []
  }
  assert_eq(balances.length(), 3)
  assert_eq(balances[0], { name: "Alice", cents: 6033, })
  assert_eq(balances[1], { name: "Bob", cents: -17, })
  assert_eq(balances[2], { name: "Carol", cents: -6016, })
  let mut sum = 0
  for balance in balances {
    sum = sum + balance.cents
  }
  assert_eq(sum, 0)
}

///|
test "compute_balances rejects duplicate participants" {
  let expenses = [
    @moon-splitbill.equal_expense("Alice", 1000, ["Alice", "Alice"], ""),
  ]
  assert_true(
    match @moon-splitbill.compute_balances(expenses) {
      Err(_) => true
      Ok(_) => false
    },
  )
}

///|
test "settle pairs largest debtor with largest creditor" {
  let balances : Array[@moon-splitbill.Balance] = [
    { name: "Alice", cents: 6033, },
    { name: "Bob", cents: -17, },
    { name: "Carol", cents: -6016, },
  ]
  assert_eq(@moon-splitbill.settle(balances), [
    { from: "Carol", to: "Alice", cents: 6016, },
    { from: "Bob", to: "Alice", cents: 17, },
  ])
}

///|
test "settle needs at most n-1 transfers and zeroes everyone" {
  let balances : Array[@moon-splitbill.Balance] = [
    { name: "A", cents: 500, },
    { name: "B", cents: 300, },
    { name: "C", cents: -200, },
    { name: "D", cents: -600, },
    { name: "E", cents: 0, },
  ]
  let transfers = @moon-splitbill.settle(balances)
  assert_true(transfers.length() <= 3)
  let work : Array[@moon-splitbill.Balance] = []
  for balance in balances {
    work.push(balance)
  }
  for transfer in transfers {
    for i in 0..<work.length() {
      if work[i].name == transfer.from {
        work[i] = { name: work[i].name, cents: work[i].cents + transfer.cents, }
      }
      if work[i].name == transfer.to {
        work[i] = { name: work[i].name, cents: work[i].cents - transfer.cents, }
      }
    }
  }
  for balance in work {
    assert_eq(balance.cents, 0)
  }
}

///|
test "settle of settled balances is empty" {
  assert_eq(@moon-splitbill.settle([]).length(), 0)
  assert_eq(@moon-splitbill.settle([{ name: "A", cents: 0, }]).length(), 0)
}

///|
test "parse_bill reads comments, weights and notes" {
  let text = "# weekend trip\n" +
    "\n" +
    "Alice 120.50 Alice,Bob,Carol team dinner\n" +
    "Bob 60 Alice*2,Bob,Carol taxi\n"
  let expenses = match @moon-splitbill.parse_bill(text) {
    Ok(value) => value
    Err(_) => []
  }
  assert_eq(expenses.length(), 2)
  assert_eq(expenses[0].payer, "Alice")
  assert_eq(expenses[0].amount_cents, 12050)
  assert_eq(expenses[0].note, "team dinner")
  assert_eq(expenses[1].shares[0].weight, 2)
  assert_eq(@moon-splitbill.total_spent(expenses), 18050)
}

///|
test "parse_bill reports the offending line number" {
  let text = "Alice 10 Alice,Bob\nBob nope Alice,Bob\n"
  match @moon-splitbill.parse_bill(text) {
    Ok(_) => assert_true(false)
    Err(message) => assert_true(message.has_prefix("line 2:"))
  }
}

///|
test "parse_bill rejects zero amounts and empty participants" {
  assert_true(
    match @moon-splitbill.parse_bill("Alice 0 Alice,Bob") {
      Err(_) => true
      Ok(_) => false
    },
  )
  assert_true(
    match @moon-splitbill.parse_bill("Alice 10 Alice,,Bob") {
      Err(_) => true
      Ok(_) => false
    },
  )
}

///|
test "settle_bill_text renders a full report" {
  let report = match
    @moon-splitbill.settle_bill_text(
      "Alice 90 Alice,Bob,Carol dinner\nBob 30 Alice,Bob,Carol taxi\n",
    ) {
    Ok(value) => value
    Err(_) => ""
  }
  assert_true(report.contains("Total spent: 120.00"))
  assert_true(report.contains("Alice: 50.00"))
  assert_true(report.contains("Carol -> Alice: 40.00"))
  assert_true(report.contains("Bob -> Alice: 10.00"))
}

///|
test "empty bill renders as already settled" {
  let report = match @moon-splitbill.settle_bill_text("# nothing yet\n") {
    Ok(value) => value
    Err(_) => ""
  }
  assert_true(report.contains("Everyone is already settled up."))
}
