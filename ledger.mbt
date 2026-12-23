///|
/// Core ledger logic for moon-splitbill: expenses, weighted splitting,
/// net balances and minimum-transfer settlement.
///
/// Model: every expense has one payer and a list of shares.  A share says
/// who benefits from the expense and with what weight (weight 1 for everyone
/// means an equal split; weight 2 means "pays double").  The payer is
/// credited the full amount and each participant is debited their portion,
/// so all balances always sum to exactly zero cents.

///|
/// One participant's stake in an expense.  `weight` must be positive.
#derive(Eq, @debug.Debug)
pub(all) struct Share {
  name : String
  weight : Int32
}

///|
/// A single paid bill: `payer` fronted `amount_cents` for `shares`.
#derive(Eq, @debug.Debug)
pub(all) struct Expense {
  payer : String
  amount_cents : Int32
  shares : Array[Share]
  note : String
}

///|
/// A person's net position.  Positive means they should receive money,
/// negative means they owe money.
#derive(Eq, @debug.Debug)
pub(all) struct Balance {
  name : String
  cents : Int32
}

///|
/// One settlement payment: `from` pays `cents` to `to`.
#derive(Eq, @debug.Debug)
pub(all) struct Transfer {
  from : String
  to : String
  cents : Int32
}

///|
/// Convenience constructor for an equal-split expense.
pub fn equal_expense(
  payer : String,
  amount_cents : Int32,
  participants : Array[String],
  note : String,
) -> Expense {
  let shares : Array[Share] = []
  for name in participants {
    shares.push({ name, weight: 1, })
  }
  { payer, amount_cents, shares, note, }
}

///|
/// Validate an expense.  Returns the first problem found, or `Ok(())`.
pub fn validate_expense(expense : Expense) -> Result[Unit, String] {
  if expense.payer.trim().to_owned() == "" {
    return Err("payer name is empty")
  }
  if expense.amount_cents <= 0 {
    return Err("amount must be positive")
  }
  if expense.shares.length() == 0 {
    return Err("expense has no participants")
  }
  for i in 0..<expense.shares.length() {
    let share = expense.shares[i]
    if share.name.trim().to_owned() == "" {
      return Err("participant name is empty")
    }
    if share.weight <= 0 {
      return Err("weight must be positive for " + share.name)
    }
    for j in (i + 1)..<expense.shares.length() {
      if expense.shares[j].name == share.name {
        return Err("duplicate participant: " + share.name)
      }
    }
  }
  Ok(())
}

///|
/// Split `amount_cents` across weighted shares, exact to the cent.
///
/// Each portion starts as `amount * weight / total_weight` (integer
/// division); the leftover cents (always fewer than the number of shares)
/// are handed out one each to the earliest participants.  The portions
/// therefore always sum back to `amount_cents` exactly, and the result is
/// deterministic for a given input order.
pub fn split_amount(
  amount_cents : Int32,
  shares : Array[Share],
) -> Result[Array[Balance], String] {
  if amount_cents < 0 {
    return Err("amount must not be negative")
  }
  if shares.length() == 0 {
    return Err("no shares to split across")
  }
  let mut total_weight = 0
  for share in shares {
    if share.weight <= 0 {
      return Err("weight must be positive for " + share.name)
    }
    total_weight = total_weight + share.weight
  }
  let portions : Array[Balance] = []
  let mut allocated = 0
  for share in shares {
    let portion = amount_cents * share.weight / total_weight
    allocated = allocated + portion
    portions.push({ name: share.name, cents: portion, })
  }
  let mut leftover = amount_cents - allocated
  let mut i = 0
  while leftover > 0 {
    let current = portions[i]
    portions[i] = { name: current.name, cents: current.cents + 1, }
    leftover = leftover - 1
    i = i + 1
  }
  Ok(portions)
}

///|
/// Find a person's index in a balance list, or -1.
fn index_of(balances : Array[Balance], name : String) -> Int32 {
  for i in 0..<balances.length() {
    if balances[i].name == name {
      return i
    }
  }
  -1
}

///|
/// Add `delta` cents to a person's balance, creating the entry if needed.
/// People keep first-appearance order so reports are stable.
fn add_balance(balances : Array[Balance], name : String, delta : Int32) -> Unit {
  let idx = index_of(balances, name)
  if idx < 0 {
    balances.push({ name, cents: delta, })
  } else {
    let current = balances[idx]
    balances[idx] = { name: current.name, cents: current.cents + delta, }
  }
}

///|
/// Compute everyone's net balance over a list of expenses.
///
/// The payer of each expense is credited the full amount; each participant
/// is debited their portion.  Balances sum to zero.  The first invalid
/// expense aborts the whole computation with its error message.
pub fn compute_balances(
  expenses : Array[Expense],
) -> Result[Array[Balance], String] {
  let balances : Array[Balance] = []
  for expense in expenses {
    match validate_expense(expense) {
      Err(message) => return Err(message)
      Ok(_) => ()
    }
    match split_amount(expense.amount_cents, expense.shares) {
      Err(message) => return Err(message)
      Ok(portions) => {
        add_balance(balances, expense.payer, expense.amount_cents)
        for portion in portions {
          add_balance(balances, portion.name, -portion.cents)
        }
      }
    }
  }
  Ok(balances)
}

///|
/// Total spent across all expenses, in cents.
pub fn total_spent(expenses : Array[Expense]) -> Int32 {
  let mut total = 0
  for expense in expenses {
    total = total + expense.amount_cents
  }
  total
}

///|
/// Turn net balances into a short list of settlement transfers.
///
/// Greedy matching: repeatedly pair the largest debtor with the largest
/// creditor and move as much as possible.  This settles everyone with at
/// most `n - 1` transfers for `n` people with a non-zero balance, and each
/// transfer fully settles at least one side.  Zero balances are ignored.
/// Input balances must sum to zero (as `compute_balances` guarantees).
pub fn settle(balances : Array[Balance]) -> Array[Transfer] {
  let work : Array[Balance] = []
  for balance in balances {
    if balance.cents != 0 {
      work.push(balance)
    }
  }
  let transfers : Array[Transfer] = []
  while true {
    let mut debtor = -1
    let mut creditor = -1
    for i in 0..<work.length() {
      if work[i].cents < 0 && (debtor < 0 || work[i].cents < work[debtor].cents) {
        debtor = i
      }
      if work[i].cents > 0 &&
        (creditor < 0 || work[i].cents > work[creditor].cents) {
        creditor = i
      }
    }
    if debtor < 0 || creditor < 0 {
      break
    }
    let owed = -work[debtor].cents
    let due = work[creditor].cents
    let amount = if owed < due { owed } else { due }
    transfers.push({
      from: work[debtor].name,
      to: work[creditor].name,
      cents: amount,
    })
    let d = work[debtor]
    work[debtor] = { name: d.name, cents: d.cents + amount, }
    let c = work[creditor]
    work[creditor] = { name: c.name, cents: c.cents - amount, }
  }
  transfers
}
