///|
/// A person's permitted group IDs. Multiple entries intersect; an empty list
/// permits no group. An omitted person is unrestricted.
#derive(Eq, Debug, ToJson, FromJson)
pub(all) struct Availability {
  person : String
  groups : Array[String]
}

///|
/// Verify availability references separately from logical feasibility.
pub fn validate_availability(
  problem : Problem,
  availability : Array[Availability],
) -> Array[Diagnostic] {
  let issues = validate_problem(problem)
  if issues.length() > 0 {
    return issues
  }
  for rule in availability {
    if find_person(problem, rule.person) is None {
      issues.push(
        diagnostic(
          "unknown_person",
          "Availability references undeclared person " + rule.person,
        ),
      )
    }
    for group in rule.groups {
      if find_group(problem, group) is None {
        issues.push(
          diagnostic(
            "unknown_group",
            "Availability references undeclared group " + group,
          ),
        )
      }
    }
  }
  issues
}

///|
/// Independent verifier for allocations with availability restrictions.
pub fn validate_assignment_with_availability(
  problem : Problem,
  assignments : Array[Assignment],
  availability : Array[Availability],
) -> Array[Diagnostic] {
  let issues = validate_availability(problem, availability)
  if issues.length() > 0 {
    return issues
  }
  let assignment_issues = validate_assignment(problem, assignments)
  for rule in availability {
    for entry in assignments {
      if entry.person == rule.person && !rule.groups.contains(entry.group) {
        assignment_issues.push(
          diagnostic(
            "availability_violation",
            "Person " + rule.person + " cannot join group " + entry.group,
          ),
        )
      }
    }
  }
  assignment_issues
}
