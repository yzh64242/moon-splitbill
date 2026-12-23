///|
/// Human-readable settlement report for moon-splitbill.

///|
/// Render balances and settlement transfers as plain text, for example:
///
/// ```text
/// Total spent: 120.00
///
/// Balances (positive = should receive, negative = owes):
///   Alice: 50.00
///   Bob: -10.00
///   Carol: -40.00
///
/// Settlement (2 transfers):
///   Carol -> Alice: 40.00
///   Bob -> Alice: 10.00
/// ```
pub fn render_report(expenses : Array[Expense]) -> Result[String, String] {
  let balances = match compute_balances(expenses) {
    Err(message) => return Err(message)
    Ok(value) => value
  }
  let transfers = settle(balances)
  let mut out = "Total spent: " + format_money(total_spent(expenses)) + "\n"
  out = out + "\nBalances (positive = should receive, negative = owes):\n"
  if balances.length() == 0 {
    out = out + "  (no expenses)\n"
  }
  for balance in balances {
    out = out + "  " + balance.name + ": " + format_money(balance.cents) + "\n"
  }
  out = out +
    "\nSettlement (" +
    transfers.length().to_string() +
    " transfers):\n"
  if transfers.length() == 0 {
    out = out + "  Everyone is already settled up.\n"
  }
  for transfer in transfers {
    out = out +
      "  " +
      transfer.from +
      " -> " +
      transfer.to +
      ": " +
      format_money(transfer.cents) +
      "\n"
  }
  Ok(out)
}

///|
/// Parse bill text and render its settlement report in one step.
/// This is the entry point the CLI uses.
pub fn settle_bill_text(text : String) -> Result[String, String] {
  match parse_bill(text) {
    Err(message) => Err(message)
    Ok(expenses) => render_report(expenses)
  }
}
