///|
/// Emit even CLI usage failures in the same stable report format.
fn fail_usage(message : String) -> Unit {
  let report : @moonseat.Report = {
    status: InvalidInput,
    assignments: [],
    explored: 0,
    diagnostics: [{ code: "invalid_arguments", message, }],
  }
  println(@moonseat.report_json(report))
  @env.exit(2)
}

///|
fn main {
  let args = @env.args()
  if args.length() == 2 && args[1] == "--help" {
    println("Usage: moon run cmd/main -- '<problem JSON>' [max_nodes]")
    println("Example: moon run cmd/main -- \"$(cat examples/classroom.json)\"")
    println("Exit: 0 solved, 2 invalid input, 3 infeasible, 4 budget exceeded")
    return
  }
  if args.length() < 2 || args.length() > 3 {
    fail_usage(
      "Expected a JSON argument and optional decimal search node budget",
    )
    return
  }
  let max_nodes = if args.length() == 3 {
    @string.parse_int(args[2], radix=10) catch {
      _ => {
        fail_usage("Search budget must be an integer")
        return
      }
    }
  } else {
    100000
  }
  let report = @moonseat.solve_json(args[1], max_nodes~)
  println(@moonseat.report_json(report))
  let code = match report.status {
    Solved => 0
    InvalidInput => 2
    Infeasible => 3
    BudgetExceeded => 4
  }
  if code != 0 {
    @env.exit(code)
  }
}
