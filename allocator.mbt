///|
/// A named group with a nonnegative capacity.
#derive(Eq, Debug, FromJson, ToJson)
pub(all) struct Group {
  id : String
  capacity : Int32
}

///|
/// Two named people in a together or apart constraint.
#derive(Eq, Debug, FromJson, ToJson)
pub(all) struct Pair {
  a : String
  b : String
}

///|
/// Fixed group placement.
#derive(Eq, Debug, FromJson, ToJson)
pub(all) struct Lock {
  person : String
  group : String
}

///|
/// A grouping instance. IDs are opaque strings, not actual names.
#derive(Eq, Debug, FromJson, ToJson)
pub(all) struct Problem {
  people : Array[String]
  groups : Array[Group]
  together : Array[Pair]
  apart : Array[Pair]
  fixed : Array[Lock]
}

///|
/// A single person-to-group mapping.
#derive(Eq, Debug, FromJson, ToJson)
pub(all) struct Assignment {
  person : String
  group : String
}

///|
/// A stable machine-readable diagnostic code with a human-readable explanation.
#derive(Eq, Debug, FromJson, ToJson)
pub(all) struct Diagnostic {
  code : String
  message : String
}

///|
/// Outcome. BudgetExceeded means the search did not prove infeasibility.
#derive(Eq, Debug)
pub(all) enum Status {
  Solved
  Infeasible
  InvalidInput
  BudgetExceeded
}

///|
pub fn Status::label(self : Status) -> String {
  match self {
    Solved => "solved"
    Infeasible => "infeasible"
    InvalidInput => "invalid_input"
    BudgetExceeded => "budget_exceeded"
  }
}

///|
/// A complete feasible allocation or empty assignments on non-success.
#derive(Eq, Debug)
pub(all) struct Report {
  status : Status
  assignments : Array[Assignment]
  explored : Int32
  diagnostics : Array[Diagnostic]
}

///|
fn diagnostic(code : String, message : String) -> Diagnostic {
  { code, message, }
}

///|
fn failure(
  status : Status,
  code : String,
  message : String,
  explored~ : Int32 = 0,
) -> Report {
  {
    status,
    assignments: [],
    explored,
    diagnostics: [diagnostic(code, message)],
  }
}

///|
fn find_person(problem : Problem, id : String) -> Int32? {
  for i, person in problem.people {
    if person == id {
      return Some(i)
    }
  }
  None
}

///|
fn find_group(problem : Problem, id : String) -> Int32? {
  for i, group in problem.groups {
    if group.id == id {
      return Some(i)
    }
  }
  None
}

///|
/// Validate structural input, not logical feasibility.
pub fn validate_problem(problem : Problem) -> Array[Diagnostic] {
  let issues : Array[Diagnostic] = []
  if problem.people.length() > 256 {
    issues.push(diagnostic("people_limit", "At most 256 people are supported"))
  }
  if problem.groups.length() > 128 {
    issues.push(diagnostic("group_limit", "At most 128 groups are supported"))
  }
  // Stop before inspecting arbitrarily large inputs with quadratic duplicate checks.
  if issues.length() > 0 {
    return issues
  }
  for i, person in problem.people {
    if person == "" {
      issues.push(
        diagnostic("empty_person", "Person ID at index \{i} is empty"),
      )
    }
    for j in 0..<i {
      if problem.people[j] == person {
        issues.push(
          diagnostic("duplicate_person", "Duplicate person ID: \{person}"),
        )
        break
      }
    }
  }
  for i, group in problem.groups {
    if group.id == "" {
      issues.push(diagnostic("empty_group", "Group ID at index \{i} is empty"))
    }
    if group.capacity < 0 {
      issues.push(
        diagnostic(
          "negative_capacity",
          "Negative capacity for group \{group.id}",
        ),
      )
    }
    for j in 0..<i {
      if problem.groups[j].id == group.id {
        issues.push(
          diagnostic("duplicate_group", "Duplicate group ID: \{group.id}"),
        )
        break
      }
    }
  }
  for pair in problem.together {
    if find_person(problem, pair.a) is None ||
      find_person(problem, pair.b) is None {
      issues.push(
        diagnostic(
          "unknown_person",
          "Together rule references an undeclared person: \{pair.a}, \{pair.b}",
        ),
      )
    }
  }
  for pair in problem.apart {
    if find_person(problem, pair.a) is None ||
      find_person(problem, pair.b) is None {
      issues.push(
        diagnostic(
          "unknown_person",
          "Apart rule references an undeclared person: \{pair.a}, \{pair.b}",
        ),
      )
    }
  }
  for lock in problem.fixed {
    if find_person(problem, lock.person) is None {
      issues.push(
        diagnostic(
          "unknown_person",
          "Fixed rule references undeclared person \{lock.person}",
        ),
      )
    }
    if find_group(problem, lock.group) is None {
      issues.push(
        diagnostic(
          "unknown_group",
          "Fixed rule references undeclared group \{lock.group}",
        ),
      )
    }
  }
  issues
}
/// Check a proposed assignment independently of the search algorithm.

///|
/// An empty diagnostic list means every person is assigned exactly once and

///|
/// every capacity, pair and fixed rule is respected.
pub fn validate_assignment(
  problem : Problem,
  assignments : Array[Assignment],
) -> Array[Diagnostic] {
  let issues = validate_problem(problem)
  if issues.length() > 0 {
    return issues
  }
  let n = problem.people.length()
  let m = problem.groups.length()
  let seen = Array::make(n, false)
  let assigned = Array::make(n, -1)
  let counts = Array::make(m, 0)
  for entry in assignments {
    let person_index = find_person(problem, entry.person)
    let group_index = find_group(problem, entry.group)
    if person_index is None {
      issues.push(
        diagnostic(
          "unknown_person",
          "Assignment contains undeclared person \{entry.person}",
        ),
      )
    }
    if group_index is None {
      issues.push(
        diagnostic(
          "unknown_group",
          "Assignment contains undeclared group \{entry.group}",
        ),
      )
    }
    if person_index is Some(i) {
      if seen[i] {
        issues.push(
          diagnostic(
            "duplicate_assignment",
            "Person appears more than once: \{entry.person}",
          ),
        )
      } else {
        seen[i] = true
        if group_index is Some(g) {
          assigned[i] = g
          counts[g] = counts[g] + 1
        }
      }
    }
  }
  for i, person in problem.people {
    if assigned[i] < 0 {
      issues.push(
        diagnostic(
          "missing_person",
          "Person has no valid assignment: \{person}",
        ),
      )
    }
  }
  for g, group in problem.groups {
    if counts[g] > group.capacity {
      issues.push(
        diagnostic("capacity_exceeded", "Group \{group.id} exceeds capacity"),
      )
    }
  }
  for pair in problem.together {
    if find_person(problem, pair.a) is Some(a) &&
      find_person(problem, pair.b) is Some(b) {
      if assigned[a] >= 0 && assigned[b] >= 0 && assigned[a] != assigned[b] {
        issues.push(
          diagnostic(
            "together_violation",
            "Together rule violated: \{pair.a}, \{pair.b}",
          ),
        )
      }
    }
  }
  for pair in problem.apart {
    if find_person(problem, pair.a) is Some(a) &&
      find_person(problem, pair.b) is Some(b) {
      if assigned[a] >= 0 && assigned[a] == assigned[b] {
        issues.push(
          diagnostic(
            "apart_violation",
            "Apart rule violated: \{pair.a}, \{pair.b}",
          ),
        )
      }
    }
  }
  for lock in problem.fixed {
    if find_person(problem, lock.person) is Some(i) &&
      find_group(problem, lock.group) is Some(g) {
      if assigned[i] >= 0 && assigned[i] != g {
        issues.push(
          diagnostic(
            "fixed_violation",
            "Fixed person \{lock.person} is not in group \{lock.group}",
          ),
        )
      }
    }
  }
  issues
}
