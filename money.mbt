///|
/// Money handling for moon-splitbill.
///
/// All amounts are stored as integer cents (`Int`) so that splitting a bill
/// never loses or invents a cent through floating-point rounding.  This file
/// converts between human-readable decimal strings such as `"120.50"` and
/// integer cents, and formats cents back for display.

///|
/// Parse a non-negative decimal amount into integer cents.
///
/// Accepted forms: `"120"`, `"120.5"`, `"120.50"`, `"0.01"`, with optional
/// surrounding whitespace.  Rejected: empty text, signs, thousands separators,
/// more than two decimal places, a trailing dot, or any non-digit character.
/// The result is exact: `parse_money("0.1") + parse_money("0.2")` is 30 cents.
pub fn parse_money(text : String) -> Result[Int32, String] {
  let s = text.trim().to_owned()
  if s == "" {
    return Err("amount is empty")
  }
  let parts = s.split(".").collect()
  if parts.length() > 2 {
    return Err("invalid amount: " + text)
  }
  let whole = parts[0].to_owned()
  if whole == "" {
    return Err("invalid amount: " + text)
  }
  let mut cents = 0
  for c in whole {
    if c < '0' || c > '9' {
      return Err("invalid amount: " + text)
    }
    cents = cents * 10 + (c.to_int() - '0'.to_int())
  }
  cents = cents * 100
  if parts.length() == 2 {
    let frac = parts[1].to_owned()
    if frac == "" || frac.length() > 2 {
      return Err("amount must have 1 or 2 decimal places: " + text)
    }
    let mut frac_value = 0
    for c in frac {
      if c < '0' || c > '9' {
        return Err("invalid amount: " + text)
      }
      frac_value = frac_value * 10 + (c.to_int() - '0'.to_int())
    }
    if frac.length() == 1 {
      frac_value = frac_value * 10
    }
    cents = cents + frac_value
  }
  Ok(cents)
}

///|
/// Format integer cents as a decimal string with exactly two places.
/// Negative values (a person who owes money) get a leading minus sign:
/// `format_money(-505)` is `"-5.05"` and `format_money(12050)` is `"120.50"`.
pub fn format_money(cents : Int32) -> String {
  let sign = if cents < 0 { "-" } else { "" }
  let abs = if cents < 0 { -cents } else { cents }
  let whole = abs / 100
  let frac = abs % 100
  let frac_text = if frac < 10 {
    "0" + frac.to_string()
  } else {
    frac.to_string()
  }
  sign + whole.to_string() + "." + frac_text
}
