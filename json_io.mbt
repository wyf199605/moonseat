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
  match value {
    Object(map) => {
      let fields = ["people", "groups", "together", "apart", "fixed"]
      let available = map.contains("availability")
      if available {
        fields.push("availability")
      }
      if !exact_fields(value, fields) {
        return false
      }
      array_objects_match(map["groups"], ["id", "capacity"]) &&
      array_objects_match(map["together"], ["a", "b"]) &&
      array_objects_match(map["apart"], ["a", "b"]) &&
      array_objects_match(map["fixed"], ["person", "group"]) &&
      (
        !available ||
        array_objects_match(map["availability"], ["person", "groups"])
      )
    }
    _ => false
  }
}

///|
fn decode_problem(
  input : String,
) -> Result[(Problem, Array[Availability]), Diagnostic] {
  let parsed = @json.parse(input, reject_duplicate_keys=true) catch {
    err => return Err(diagnostic("invalid_json", err.to_string()))
  }
  if !exact_problem_shape(parsed) {
    return Err(
      diagnostic(
        "invalid_schema", "Expected required people, groups, together, apart, fixed and optional availability with documented fields",
      ),
    )
  }
  let problem : Problem = @json.from_json(parsed) catch {
    err => return Err(diagnostic("invalid_schema", err.to_string()))
  }
  let availability : Array[Availability] = match parsed {
    Object(map) =>
      if map.contains("availability") {
        @json.from_json(map["availability"]) catch {
          err => return Err(diagnostic("invalid_schema", err.to_string()))
        }
      } else {
        []
      }
    _ => []
  }
  Ok((problem, availability))
}

///|
/// Decode strict JSON input then solve.
pub fn solve_json(input : String, max_nodes~ : Int32 = 100000) -> Report {
  match decode_problem(input) {
    Ok((problem, availability)) =>
      solve_with_availability(problem, availability, max_nodes~)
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
  let (problem, availability) = match decode_problem(problem_json) {
    Ok(decoded) => decoded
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
  let issues = validate_assignment_with_availability(
    problem, assignments, availability,
  )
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
    Ok((problem, _)) => summarize_assignment(problem, checked.assignments)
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
    Ok((problem, availability)) => {
      let moved = preview_move(
        problem,
        checked.assignments,
        person,
        target_group,
      )
      if moved.status != Solved {
        return moved
      }
      let issues = validate_assignment_with_availability(
        problem,
        moved.assignments,
        availability,
      )
      if issues.length() > 0 {
        {
          status: InvalidInput,
          assignments: [],
          explored: 0,
          diagnostics: issues,
        }
      } else {
        moved
      }
    }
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
/// Preview an atomic component swap from JSON, retaining availability rules.
pub fn preview_swap_json(
  problem_json : String,
  assignments_json : String,
  person_a : String,
  person_b : String,
) -> Report {
  let checked = check_assignment_json(problem_json, assignments_json)
  if checked.status != Solved {
    return checked
  }
  match decode_problem(problem_json) {
    Ok((problem, availability)) => {
      let swapped = preview_swap(
        problem,
        checked.assignments,
        person_a,
        person_b,
      )
      if swapped.status != Solved {
        return swapped
      }
      let issues = validate_assignment_with_availability(
        problem,
        swapped.assignments,
        availability,
      )
      if issues.length() > 0 {
        {
          status: InvalidInput,
          assignments: [],
          explored: 0,
          diagnostics: issues,
        }
      } else {
        swapped
      }
    }
    Err(issue) =>
      {
        status: InvalidInput,
        assignments: [],
        explored: 0,
        diagnostics: [issue],
      }
  }
}
