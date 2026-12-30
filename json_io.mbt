///| Exact object field sets prevent a typo from silently discarding a constraint.
fn exact_fields(value : Json, fields : Array[String]) -> Bool {
  match value {
    Object(map) => {
      map.length() == fields.length() && fields.all(key => map.contains(key))
    }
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
    Object(map) => {
      array_objects_match(map["groups"], ["id", "capacity"]) &&
      array_objects_match(map["together"], ["a", "b"]) &&
      array_objects_match(map["apart"], ["a", "b"]) &&
      array_objects_match(map["fixed"], ["person", "group"])
    }
    _ => false
  }
}

///| Decode strict JSON input, then solve. Unknown/missing fields, duplicate keys
///| and type errors are invalid input, not infeasible.
pub fn solve_json(input : String, max_nodes? : Int = 100000) -> Report {
  let parsed = try {
    @json.parse(input, reject_duplicate_keys=true)
  } catch {
    err => return failure(InvalidInput, "invalid_json", err.to_string())
  }
  if !exact_problem_shape(parsed) {
    return failure(InvalidInput, "invalid_schema", "Expected precisely people, groups, together, apart, fixed and their documented fields")
  }
  let problem : Problem = try {
    @json.from_json(parsed)
  } catch {
    err => return failure(InvalidInput, "invalid_schema", err.to_string())
  }
  solve(problem, max_nodes=max_nodes)
}

///| Stable machine-readable result. Status is a plain lowercase string.
pub fn report_json(report : Report) -> String {
  let object : Map[String, Json] = {
    "status": Json::string(report.status.label()),
    "assignments": @json.to_json(report.assignments),
    "explored": @json.to_json(report.explored),
    "diagnostics": @json.to_json(report.diagnostics),
  }
  Json::object(object).stringify()
}
