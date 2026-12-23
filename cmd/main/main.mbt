///|
/// moon-splitbill CLI.
///
/// Usage:
///   moon run cmd/main -- "Alice 120.50 Alice,Bob,Carol dinner" \
///                        "Bob 60 Alice*2,Bob,Carol taxi"
///
/// Each argument is one expense line: `<payer> <amount> <participants> [note]`
/// where participants are comma-separated and may carry a weight
/// (`Alice*2`).  With no arguments a small demo bill is settled instead.
/// `--help` prints this usage.
fn main {
  let args = @env.args()
  let mut lines : Array[String] = []
  for i in 1..<args.length() {
    lines.push(args[i])
  }
  if lines.length() == 1 && (lines[0] == "--help" || lines[0] == "-h") {
    println("moon-splitbill - exact-cent AA bill splitting")
    println("")
    println(
      "Usage: moon run cmd/main -- \"<expense line>\" [\"<expense line>\" ...]",
    )
    println("Expense line: <payer> <amount> <participants> [note]")
    println(
      "Participants are comma-separated, optionally weighted: Alice*2,Bob,Carol",
    )
    println("Example:")
    println(
      "  moon run cmd/main -- \"Alice 120.50 Alice,Bob,Carol dinner\" \"Bob 60 Alice,Bob,Carol taxi\"",
    )
    return
  }
  if lines.length() == 0 {
    lines = [
      "Alice 120.50 Alice,Bob,Carol team dinner", "Bob 60 Alice*2,Bob,Carol taxi",
      "Carol 45.90 Alice,Bob,Carol snacks",
    ]
    println("(demo bill - pass expense lines as arguments to settle your own)")
    println("")
  }
  let mut text = ""
  for line in lines {
    text = text + line + "\n"
  }
  match @lib.settle_bill_text(text) {
    Ok(report) => println(report)
    Err(message) => println("Error: " + message)
  }
}
