///|
fn problem(
  people : Array[String],
  groups : Array[@moonseat.Group],
  together~ : Array[@moonseat.Pair] = [],
  apart~ : Array[@moonseat.Pair] = [],
  fixed~ : Array[@moonseat.Lock] = [],
) -> @moonseat.Problem {
  { people, groups, together, apart, fixed, }
}

///|
test "complete feasible assignment respects all constraints" {
  let p = problem(
    ["a", "b", "c", "d"],
    [{ id: "X", capacity: 2, }, { id: "Y", capacity: 2, }],
    together=[{ a: "a", b: "b", }],
    apart=[{ a: "a", b: "c", }],
    fixed=[{ person: "b", group: "Y", }],
  )
  let report = @moonseat.solve(p)
  assert_eq(report.status.label(), "solved")
  assert_eq(report.assignments, [
    { person: "a", group: "Y", },
    { person: "b", group: "Y", },
    { person: "c", group: "X", },
    { person: "d", group: "X", },
  ])
  assert_eq(@moonseat.validate_assignment(p, report.assignments).length(), 0)
}

///|
test "empty instance succeeds with no search" {
  let r = @moonseat.solve(problem([], []), max_nodes=0)
  assert_eq(r.status.label(), "solved")
  assert_eq(r.assignments.length(), 0)
  assert_eq(r.explored, 0)
}

///|
test "unknown references are invalid input" {
  let p = problem(["a"], [{ id: "X", capacity: 1, }], together=[
    { a: "a", b: "ghost", },
  ])
  let r = @moonseat.solve(p)
  assert_eq(r.status.label(), "invalid_input")
  assert_eq(r.assignments.length(), 0)
  assert_true(r.diagnostics.length() > 0)
}

///|
test "duplicate person and negative capacity are invalid" {
  let p = problem(["a", "a"], [{ id: "X", capacity: -1, }])
  let r = @moonseat.solve(p)
  assert_eq(r.status.label(), "invalid_input")
  assert_eq(r.diagnostics.length(), 2)
}

///|
test "transitive together and apart contradict" {
  let p = problem(
    ["a", "b", "c"],
    [{ id: "X", capacity: 3, }],
    together=[{ a: "a", b: "b", }, { a: "c", b: "b", }],
    apart=[{ a: "a", b: "c", }],
  )
  let r = @moonseat.solve(p)
  assert_eq(r.status.label(), "infeasible")
  assert_eq(r.assignments.length(), 0)
  assert_eq(r.diagnostics[0].code, "same_component_conflict")
}

///|
test "together component fixed to two groups contradicts" {
  let p = problem(
    ["a", "b"],
    [{ id: "X", capacity: 2, }, { id: "Y", capacity: 2, }],
    together=[{ a: "a", b: "b", }],
    fixed=[{ person: "a", group: "X", }, { person: "b", group: "Y", }],
  )
  let r = @moonseat.solve(p)
  assert_eq(r.status.label(), "infeasible")
  assert_eq(r.diagnostics[0].code, "conflicting_locks")
}

///|
test "aggregate capacity not enough" {
  let p = problem(["a", "b"], [{ id: "X", capacity: 1, }])
  let r = @moonseat.solve(p)
  assert_eq(r.status.label(), "infeasible")
  assert_eq(r.diagnostics[0].code, "insufficient_capacity")
}

///|
test "a together component cannot fit any group" {
  let p = problem(
    ["a", "b", "c"],
    [{ id: "X", capacity: 2, }, { id: "Y", capacity: 2, }],
    together=[{ a: "a", b: "b", }, { a: "b", b: "c", }],
  )
  let r = @moonseat.solve(p)
  assert_eq(r.status.label(), "infeasible")
  assert_eq(r.diagnostics[0].code, "component_too_large")
}

///|
test "triangle conflicts cannot be allocated to two groups" {
  let p = problem(
    ["a", "b", "c"],
    [{ id: "X", capacity: 3, }, { id: "Y", capacity: 3, }],
    apart=[{ a: "a", b: "b", }, { a: "b", b: "c", }, { a: "a", b: "c", }],
  )
  let r = @moonseat.solve(p, max_nodes=100)
  assert_eq(r.status.label(), "infeasible")
  assert_eq(r.diagnostics[0].code, "search_exhausted")
  assert_true(r.explored > 0)
  assert_eq(r.assignments.length(), 0)
}

///|
test "branch budget is not a proof of infeasibility" {
  let p = problem(["a", "b"], [{ id: "X", capacity: 2, }])
  let r = @moonseat.solve(p, max_nodes=1)
  assert_eq(r.status.label(), "budget_exceeded")
  assert_eq(r.explored, 1)
  assert_eq(r.assignments.length(), 0)
  let solved = @moonseat.solve(p, max_nodes=2)
  assert_eq(solved.status.label(), "solved")
  assert_eq(solved.explored, 2)
}

///|
test "same input produces identical report" {
  let p = problem(
    ["a", "b", "c"],
    [{ id: "X", capacity: 2, }, { id: "Y", capacity: 2, }],
    apart=[{ a: "a", b: "b", }],
  )
  assert_eq(@moonseat.solve(p), @moonseat.solve(p))
}

///|
test "assignment verifier detects missing duplicate and unknown group" {
  let p = problem(["a", "b"], [{ id: "X", capacity: 2, }])
  let issues = @moonseat.validate_assignment(p, [
    { person: "a", group: "X", },
    { person: "a", group: "ghost", },
  ])
  assert_true(issues.length() >= 2)
  assert_true(issues.any(d => d.code == "duplicate_assignment"))
  assert_true(issues.any(d => d.code == "missing_person"))
  assert_true(issues.any(d => d.code == "unknown_group"))
}

///|
test "JSON adapter decodes synthetic request and emits stable schema" {
  let r = @moonseat.solve_json(
    (
      #|{"people":["a","b"],"groups":[{"id":"X","capacity":2}],"together":[],"apart":[],"fixed":[]}
    ),
  )
  assert_eq(r.status.label(), "solved")
  let output = @moonseat.report_json(r)
  assert_true(output.contains("\"status\":\"solved\""))
  assert_true(output.contains("\"assignments\""))
  assert_true(output.contains("\"explored\":2"))
}

///|
test "JSON adapter rejects malformed content and duplicate keys" {
  let malformed = @moonseat.solve_json("{invalid")
  assert_eq(malformed.status.label(), "invalid_input")
  assert_eq(malformed.diagnostics[0].code, "invalid_json")
  let duplicate = @moonseat.solve_json(
    (
      #|{"people":[],"people":[],"groups":[],"together":[],"apart":[],"fixed":[]}
    ),
  )
  assert_eq(duplicate.status.label(), "invalid_input")
  assert_eq(duplicate.diagnostics[0].code, "invalid_json")
}

///|
test "JSON adapter rejects malformed schema" {
  let r = @moonseat.solve_json(
    (
      #|{"people":["a"],"groups":[{"id":"X","capacity":"two"}],"together":[],"apart":[],"fixed":[]}
    ),
  )
  assert_eq(r.status.label(), "invalid_input")
  assert_eq(r.diagnostics[0].code, "invalid_schema")
}

///|
test "JSON adapter rejects unexpected fields rather than silently dropping constraints" {
  let p =
    #|{"people":[],"groups":[],"together":[],"apart":[],"fixed":[],"apartt":[{"a":"a","b":"b"}]}
  let r = @moonseat.solve_json(p)
  assert_eq(r.status.label(), "invalid_input")
  assert_eq(r.diagnostics[0].code, "invalid_schema")
  let nested =
    #|{"people":[],"groups":[{"id":"X","capacity":2,"unexpected":true}],"together":[],"apart":[],"fixed":[]}
  assert_eq(@moonseat.solve_json(nested).status.label(), "invalid_input")
}
