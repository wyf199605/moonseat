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
fn emit(report : @moonseat.Report) -> Unit {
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

///|
fn main {
  let args = @env.args()
  if args.length() == 2 && args[1] == "--help" {
    println("Usage: moon run cmd/main -- '<problem JSON>' [max_nodes]")
    println("Example: moon run cmd/main -- \"$(cat examples/classroom.json)\"")
    println(
      "Verify: moon run cmd/main -- --check '<problem JSON>' '<assignment array JSON>'",
    )
    println(
      "Summary: moon run cmd/main -- --summary '<problem JSON>' '<assignment array JSON>'",
    )
    println(
      "Move: moon run cmd/main -- --move '<problem JSON>' '<assignment array JSON>' person target_group",
    )
    println(
      "Swap: moon run cmd/main -- --swap '<problem JSON>' '<assignment array JSON>' person_a person_b",
    )
    println("Exit: 0 solved, 2 invalid input, 3 infeasible, 4 budget exceeded")
    return
  }
  if args.length() > 1 && args[1] == "--swap" {
    if args.length() != 6 {
      fail_usage(
        "Expected --swap, problem JSON, assignment array JSON, person A, person B",
      )
      return
    }
    emit(@moonseat.preview_swap_json(args[2], args[3], args[4], args[5]))
    return
  }
  if args.length() > 1 && args[1] == "--move" {
    if args.length() != 6 {
      fail_usage(
        "Expected --move, problem JSON, assignment array JSON, person, target group",
      )
      return
    }
    emit(@moonseat.preview_move_json(args[2], args[3], args[4], args[5]))
    return
  }
  if args.length() > 1 && args[1] == "--summary" {
    if args.length() != 4 {
      fail_usage("Expected --summary, problem JSON, assignment array JSON")
      return
    }
    match @moonseat.summarize_json(args[2], args[3]) {
      Ok(groups) => println(@json.to_json(groups).stringify())
      Err(issues) =>
        emit({
          status: InvalidInput,
          assignments: [],
          explored: 0,
          diagnostics: issues,
        })
    }
    return
  }
  if args.length() > 1 && args[1] == "--check" {
    if args.length() != 4 {
      fail_usage("Expected --check, problem JSON, assignment array JSON")
      return
    }
    emit(@moonseat.check_assignment_json(args[2], args[3]))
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
  emit(@moonseat.solve_json(args[1], max_nodes~))
}
