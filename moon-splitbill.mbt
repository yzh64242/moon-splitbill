///|
/// moon-splitbill: exact-cent AA bill splitting for MoonBit.
///
/// Split shared expenses (dinners, trips, rent, team costs) without losing
/// a cent to floating-point rounding:
///
/// - `parse_money` / `format_money` convert between decimal strings and
///   integer cents.
/// - `split_amount` divides an amount across weighted shares, exact to
///   the cent, with deterministic leftover distribution.
/// - `compute_balances` nets every payer against every participant;
///   balances always sum to zero.
/// - `settle` turns balances into at most n-1 settlement transfers.
/// - `parse_bill` reads a plain-text bill, one expense per line, and
///   `settle_bill_text` renders the full settlement report.
///
/// See README.mbt.md for installation and usage examples.
