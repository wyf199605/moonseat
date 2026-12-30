///|
/// Preview moving a person and their full together-component to another group.
/// Reject infeasible moves without altering the caller's existing allocation.
pub fn preview_move(
  problem : Problem,
  assignments : Array[Assignment],
  person : String,
  target_group : String,
) -> Report {
  let issues = validate_assignment(problem, assignments)
  if issues.length() > 0 {
    return {
      status: InvalidInput,
      assignments: [],
      explored: 0,
      diagnostics: issues,
    }
  }
  let person_idx = match find_person(problem, person) {
    Some(i) => i
    None =>
      return failure(
        InvalidInput,
        "unknown_person",
        "Cannot move undeclared person " + person,
      )
  }
  if find_group(problem, target_group) is None {
    return failure(
      InvalidInput,
      "unknown_group",
      "Cannot move to undeclared group " + target_group,
    )
  }
  let norm = match normalize(problem) {
    Ok(n) => n
    Err(issue) =>
      return {
        status: InvalidInput,
        assignments: [],
        explored: 0,
        diagnostics: [issue],
      }
  }
  let component = norm.component_of[person_idx]
  let moved : Array[Assignment] = assignments.map(entry => {
    if norm.component_of[find_person(problem, entry.person).unwrap()] ==
      component {
      { person: entry.person, group: target_group, }
    } else {
      entry
    }
  })
  let diagnostics = validate_assignment(problem, moved)
  if diagnostics.length() == 0 {
    { status: Solved, assignments: moved, explored: 0, diagnostics: [], }
  } else {
    { status: InvalidInput, assignments: [], explored: 0, diagnostics, }
  }
}

///|
/// Swap two together-components as a single operation. A swap may be
/// feasible even when either one of its two moves would exceed capacity.
pub fn preview_swap(
  problem : Problem,
  assignments : Array[Assignment],
  person_a : String,
  person_b : String,
) -> Report {
  let issues = validate_assignment(problem, assignments)
  if issues.length() > 0 {
    return {
      status: InvalidInput,
      assignments: [],
      explored: 0,
      diagnostics: issues,
    }
  }
  let a = match find_person(problem, person_a) {
    Some(i) => i
    None =>
      return failure(
        InvalidInput,
        "unknown_person",
        "Cannot swap undeclared person " + person_a,
      )
  }
  let b = match find_person(problem, person_b) {
    Some(i) => i
    None =>
      return failure(
        InvalidInput,
        "unknown_person",
        "Cannot swap undeclared person " + person_b,
      )
  }
  let norm = match normalize(problem) {
    Ok(n) => n
    Err(issue) =>
      return {
        status: InvalidInput,
        assignments: [],
        explored: 0,
        diagnostics: [issue],
      }
  }
  let ca = norm.component_of[a]
  let cb = norm.component_of[b]
  let placement : Map[String, String] = Map([])
  for entry in assignments {
    placement[entry.person] = entry.group
  }
  let ga = placement[person_a]
  let gb = placement[person_b]
  let swapped : Array[Assignment] = assignments.map(entry => {
    let c = norm.component_of[find_person(problem, entry.person).unwrap()]
    if c == ca {
      { person: entry.person, group: gb, }
    } else if c == cb {
      { person: entry.person, group: ga, }
    } else {
      entry
    }
  })
  let diagnostics = validate_assignment(problem, swapped)
  if diagnostics.length() == 0 {
    { status: Solved, assignments: swapped, explored: 0, diagnostics: [], }
  } else {
    { status: InvalidInput, assignments: [], explored: 0, diagnostics, }
  }
}
