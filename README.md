# moon-splitbill

Exact-cent AA bill splitting for [MoonBit](https://www.moonbitlang.com/):
split shared expenses — team dinners, trips, rent, group orders — without
losing a cent to floating-point rounding, and settle up with the fewest
possible transfers.

All amounts are integer cents internally, so `0.1 + 0.2` is exactly `0.30`,
portions always sum back to the original amount, and everyone's net balance
always sums to exactly zero.

## Features

- **Exact money parsing/formatting** — `"120.50"` ⇄ `12050` cents, with
  strict validation (no signs, no thousands separators, max 2 decimals).
- **Equal and weighted splits** — weight `2` means "pays double"; leftover
  cents are distributed deterministically, one each to the earliest
  participants, so a split is reproducible.
- **Net balances** — each payer is credited the full amount, each
  participant debited their portion, over any number of expenses.
- **Minimum-transfer settlement** — greedy largest-debtor/largest-creditor
  matching settles `n` people in at most `n - 1` transfers.
- **Plain-text bill format** — one expense per line, with comments, weights
  and notes; errors report the offending line number.
- **Library + CLI** — use it from MoonBit code or run it directly.

## Installation

Install the MoonBit toolchain (Linux/macOS):

```bash
curl -fsSL https://cli.moonbitlang.com/install/unix.sh | bash
moon version --all
```

Add moon-splitbill to your MoonBit project from
[mooncakes.io](https://mooncakes.io):

```bash
moon add yzh64242/moon-splitbill
```

Or build from source:

```bash
git clone https://github.com/yzh64242/moon-splitbill.git
cd moon-splitbill
moon build
moon test
```

## Usage

### CLI

Each argument is one expense line:
`<payer> <amount> <participants> [note]`, where participants are
comma-separated and may carry a weight (`Alice*2` pays double).

```bash
moon run cmd/main -- \
  "Alice 120.50 Alice,Bob,Carol team dinner" \
  "Bob 60 Alice*2,Bob,Carol taxi" \
  "Carol 45.90 Alice,Bob,Carol snacks"
```

Output:

```text
Total spent: 226.40

Balances (positive = should receive, negative = owes):
  Alice: 35.03
  Bob: -10.47
  Carol: -24.56

Settlement (2 transfers):
  Carol -> Alice: 24.56
  Bob -> Alice: 10.47
```

Run `moon run cmd/main` with no arguments for a demo bill, or
`moon run cmd/main -- --help` for usage.

### Bill text format

```text
# weekend trip — lines starting with # are comments
Alice 120.50 Alice,Bob,Carol team dinner
Bob   60     Alice*2,Bob,Carol taxi
```

Names must not contain spaces, commas or `*`.

### Library

```moonbit nocheck
let bill =
  "Alice 90 Alice,Bob,Carol dinner\n" +
  "Bob 30 Alice,Bob,Carol taxi\n"
match @moon-splitbill.settle_bill_text(bill) {
  Ok(report) => println(report)
  Err(message) => println("Error: " + message)
}
```

Or work with the pieces directly:

```moonbit nocheck
///|
let expenses = [
  @moon-splitbill.equal_expense(
    "Alice",
    12050,
    ["Alice", "Bob", "Carol"],
    "dinner",
  ),
]

///|
let balances = @moon-splitbill.compute_balances(expenses) // Result[Array[Balance], String]

///|
let transfers = @moon-splitbill.settle(balances.unwrap_or([]))
```

## API

| Function | Description |
| --- | --- |
| `parse_money(text)` | Parse `"120.50"` into `12050` cents (`Result[Int, String]`) |
| `format_money(cents)` | Format cents as `"120.50"` / `"-5.05"` |
| `equal_expense(payer, cents, participants, note)` | Build an equal-split `Expense` |
| `validate_expense(expense)` | Check payer, amount, participants, weights |
| `split_amount(cents, shares)` | Weighted split, exact to the cent |
| `compute_balances(expenses)` | Net balance per person (sums to zero) |
| `total_spent(expenses)` | Sum of all expense amounts, in cents |
| `settle(balances)` | At most `n - 1` settlement `Transfer`s |
| `parse_bill(text)` | Parse plain-text bill into `Array[Expense]` |
| `render_report(expenses)` | Human-readable balances + settlement |
| `settle_bill_text(text)` | Parse and render in one step |

Types: `Share { name, weight }`, `Expense { payer, amount_cents, shares, note }`,
`Balance { name, cents }`, `Transfer { from, to, cents }`.

## Development

```bash
moon fmt            # format
moon check --deny-warn
moon build          # build library + CLI
moon test           # run blackbox + whitebox tests
moon run cmd/main   # demo bill
```

## License

Apache-2.0. See [LICENSE](LICENSE).
