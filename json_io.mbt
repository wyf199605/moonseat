///|
/// Exact object field sets prevent a typo from silently discarding a constraint.
fn exact_fields(value : Json, fields : Array[String]) -> Bool {
  match value {
    Object(map) =>
      map.length() == fields.length() && fields.all(key => map.contains(key))
    _ => false
  }
}

///|
fn array_objects_match(value : Json, keys : Array[String]) -> Bool {
  match value {
    Array(items) => items.all(item => exact_fields(item, keys))
    _ => false
  }
}

///|
fn exact_problem_shape(value : Json) -> Bool {
  if !exact_fields(value, ["people", "groups", "together", "apart", "fixed"]) {
    return false
  }
  match value {
    Object(map) =>
      array_objects_match(map["groups"], ["id", "capacity"]) &&
      array_objects_match(map["together"], ["a", "b"]) &&
      array_objects_match(map["apart"], ["a", "b"]) &&
      array_objects_match(map["fixed"], ["person", "group"])
    _ => false
  }
}

///|
fn decode_problem(input : String) -> Result[Problem, Diagnostic] {
  let parsed = @json.parse(input, reject_duplicate_keys=true) catch {
    err => return Err(diagnostic("invalid_json", err.to_string()))
  }
  if !exact_problem_shape(parsed) {
    return Err(
      diagnostic(
        "invalid_schema", "Expected precisely people, groups, together, apart, fixed and their documented fields",
      ),
    )
  }
  let problem : Problem = @json.from_json(parsed) catch {
    err => return Err(diagnostic("invalid_schema", err.to_string()))
  }
  Ok(problem)
}

///|
/// Decode strict JSON input then solve.
pub fn solve_json(input : String, max_nodes~ : Int32 = 100000) -> Report {
  match decode_problem(input) {
    Ok(problem) => solve(problem, max_nodes~)
    Err(issue) =>
      {
        status: InvalidInput,
        assignments: [],
        explored: 0,
        diagnostics: [issue],
      }
  }
}

///|
/// Verify a complete proposed allocation without running the solver.
/// The same report status is Solved if valid, InvalidInput otherwise.
pub fn check_assignment_json(
  problem_json : String,
  assignments_json : String,
) -> Report {
  let problem = match decode_problem(problem_json) {
    Ok(problem) => problem
    Err(issue) =>
      return {
        status: InvalidInput,
        assignments: [],
        explored: 0,
        diagnostics: [issue],
      }
  }
  let parsed = @json.parse(assignments_json, reject_duplicate_keys=true) catch {
    err => return failure(InvalidInput, "invalid_json", err.to_string())
  }
  if !array_objects_match(parsed, ["person", "group"]) {
    return failure(
      InvalidInput,
      "invalid_schema",
      "Expected assignment array of person/group objects",
    )
  }
  let assignments : Array[Assignment] = @json.from_json(parsed) catch {
    err => return failure(InvalidInput, "invalid_schema", err.to_string())
  }
  let issues = validate_assignment(problem, assignments)
  if issues.length() > 0 {
    { status: InvalidInput, assignments: [], explored: 0, diagnostics: issues, }
  } else {
    { status: Solved, assignments, explored: 0, diagnostics: [], }
  }
}

///|
/// Stable machine-readable result. Status is a plain lowercase string.
pub fn report_json(report : Report) -> String {
  let object : Map[String, Json] = {
    "status": Json::string(report.status.label()),
    "assignments": @json.to_json(report.assignments),
    "explored": @json.to_json(report.explored),
    "diagnostics": @json.to_json(report.diagnostics),
  }
  Json::object(object).stringify()
}

///|
/// Summarize a verified JSON allocation including empty groups.
pub fn summarize_json(
  problem_json : String,
  assignments_json : String,
) -> Result[Array[GroupSummary], Array[Diagnostic]] {
  let checked = check_assignment_json(problem_json, assignments_json)
  if checked.status != Solved {
    return Err(checked.diagnostics)
  }
  match decode_problem(problem_json) {
    Ok(problem) => summarize_assignment(problem, checked.assignments)
    Err(issue) => Err([issue])
  }
}

///|
/// JSON adapter for a non-mutating together-component move preview.
pub fn preview_move_json(
  problem_json : String,
  assignments_json : String,
  person : String,
  target_group : String,
) -> Report {
  let checked = check_assignment_json(problem_json, assignments_json)
  if checked.status != Solved {
    return checked
  }
  match decode_problem(problem_json) {
    Ok(problem) =>
      preview_move(problem, checked.assignments, person, target_group)
    Err(issue) =>
      {
        status: InvalidInput,
        assignments: [],
        explored: 0,
        diagnostics: [issue],
      }
  }
}
