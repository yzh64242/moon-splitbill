///|
/// Plain-text bill format for moon-splitbill.
///
/// One expense per line:
///
/// ```text
/// # lines starting with # are comments, blank lines are ignored
/// Alice 120.50 Alice,Bob,Carol team dinner
/// Bob   60     Alice*2,Bob,Carol taxi (Alice pays double)
/// ```
///
/// Fields: payer, amount, comma-separated participants (optionally
/// `name*weight`), then an optional free-text note.  Names must not contain
/// spaces, commas or `*`.

///|
/// Split a line into whitespace-separated tokens.
fn tokens(line : String) -> Array[String] {
  let result : Array[String] = []
  for part in line.split(" ") {
    let token = part.trim().to_owned()
    if token != "" {
      result.push(token)
    }
  }
  result
}

///|
/// Parse a positive integer weight such as `"2"`.
fn parse_weight(text : String) -> Result[Int32, String] {
  if text == "" {
    return Err("missing weight")
  }
  let mut value = 0
  for c in text {
    if c < '0' || c > '9' {
      return Err("invalid weight: " + text)
    }
    value = value * 10 + (c.to_int() - '0'.to_int())
  }
  if value <= 0 {
    return Err("weight must be positive: " + text)
  }
  Ok(value)
}

///|
/// Parse the participant field, e.g. `"Alice*2,Bob,Carol"`.
fn parse_shares(field : String) -> Result[Array[Share], String] {
  let shares : Array[Share] = []
  for item in field.split(",") {
    let entry = item.trim().to_owned()
    if entry == "" {
      return Err("empty participant in: " + field)
    }
    match entry.split_once("*") {
      Some((name_view, weight_view)) => {
        let name = name_view.trim().to_owned()
        if name == "" {
          return Err("empty participant in: " + field)
        }
        match parse_weight(weight_view.trim().to_owned()) {
          Err(message) => return Err(message)
          Ok(weight) => shares.push({ name, weight, })
        }
      }
      None => shares.push({ name: entry, weight: 1, })
    }
  }
  if shares.length() == 0 {
    return Err("no participants in: " + field)
  }
  Ok(shares)
}

///|
/// Parse one expense line.  `line_no` is only used in error messages.
pub fn parse_expense_line(
  line : String,
  line_no : Int32,
) -> Result[Expense, String] {
  let fields = tokens(line)
  if fields.length() < 3 {
    return Err(
      "line " +
      line_no.to_string() +
      ": expected '<payer> <amount> <participants> [note]'",
    )
  }
  let amount = match parse_money(fields[1]) {
    Err(message) => return Err("line " + line_no.to_string() + ": " + message)
    Ok(value) => value
  }
  let shares = match parse_shares(fields[2]) {
    Err(message) => return Err("line " + line_no.to_string() + ": " + message)
    Ok(value) => value
  }
  let mut note = ""
  for i in 3..<fields.length() {
    if note != "" {
      note = note + " "
    }
    note = note + fields[i]
  }
  let expense : Expense = {
    payer: fields[0],
    amount_cents: amount,
    shares,
    note,
  }
  match validate_expense(expense) {
    Err(message) => Err("line " + line_no.to_string() + ": " + message)
    Ok(_) => Ok(expense)
  }
}

///|
/// Parse a whole bill text into expenses, skipping blank lines and
/// `#` comment lines.  The first bad line aborts with its line number.
pub fn parse_bill(text : String) -> Result[Array[Expense], String] {
  let expenses : Array[Expense] = []
  let mut line_no = 0
  for raw in text.split("\n") {
    line_no = line_no + 1
    let line = raw.trim().to_owned()
    if line == "" {
      continue
    }
    if line.has_prefix("#") {
      continue
    }
    match parse_expense_line(line, line_no) {
      Err(message) => return Err(message)
      Ok(expense) => expenses.push(expense)
    }
  }
  Ok(expenses)
}
