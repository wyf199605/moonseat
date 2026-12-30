///|
test "availability restricts permitted groups and intersects through together rules" {
  let p : @moonseat.Problem = {
    people: ["a", "b", "c"],
    groups: [
      { id: "X", capacity: 3, },
      { id: "Y", capacity: 3, },
      { id: "Z", capacity: 3, },
    ],
    together: [{ a: "a", b: "b", }],
    apart: [{ a: "b", b: "c", }],
    fixed: [],
  }
  let availability : Array[@moonseat.Availability] = [
    { person: "a", groups: ["X", "Y"], },
    { person: "b", groups: ["Y", "Z"], },
  ]
  let r = @moonseat.solve_with_availability(p, availability)
  assert_eq(r.status.label(), "solved")
  assert_eq(r.assignments[0].group, "Y")
  assert_eq(r.assignments[1].group, "Y")
  assert_eq(
    @moonseat.validate_assignment_with_availability(
      p,
      r.assignments,
      availability,
    ).length(),
    0,
  )
  let manual : Array[@moonseat.Assignment] = [
    { person: "a", group: "X", },
    { person: "b", group: "X", },
    { person: "c", group: "Y", },
  ]
  assert_true(
    @moonseat.validate_assignment_with_availability(p, manual, availability).any(d => {
        d.code == "availability_violation"
      },
    ),
  )
  assert_eq(
    @moonseat.solve_with_availability(p, [
      { person: "a", groups: ["X"], },
      { person: "b", groups: ["Z"], },
    ]).status.label(),
    "infeasible",
  )
  assert_eq(
    @moonseat.solve_with_availability(p, [{ person: "a", groups: [], }]).status.label(),
    "infeasible",
  )
  assert_eq(
    @moonseat.solve_with_availability(p, [{ person: "a", groups: ["unknown"], }]).status.label(),
    "invalid_input",
  )
  assert_eq(
    @moonseat.solve_with_availability(p, [{ person: "unknown", groups: ["X"], }]).status.label(),
    "invalid_input",
  )
  assert_eq(@moonseat.solve_with_availability(p, []), @moonseat.solve(p))
}

///|
test "optional JSON availability survives solve, check, report, and move" {
  let input =
    #|{"people":["a"],"groups":[{"id":"X","capacity":1},{"id":"Y","capacity":1}],"together":[],"apart":[],"fixed":[],"availability":[{"person":"a","groups":["Y"]}]}
  let correct =
    #|[{"person":"a","group":"Y"}]
  let wrong =
    #|[{"person":"a","group":"X"}]
  let solved = @moonseat.solve_json(input)
  assert_eq(solved.status.label(), "solved")
  assert_eq(solved.assignments[0].group, "Y")
  assert_eq(
    @moonseat.check_assignment_json(input, correct).status.label(),
    "solved",
  )
  assert_true(
    @moonseat.check_assignment_json(input, wrong).diagnostics.any(d => {
      d.code == "availability_violation"
    }),
  )
  assert_true(@moonseat.summarize_json(input, wrong) is Err(_))
  assert_eq(
    @moonseat.preview_move_json(input, correct, "a", "X").status.label(),
    "invalid_input",
  )
  let bad =
    #|{"people":["a"],"groups":[{"id":"X","capacity":1}],"together":[],"apart":[],"fixed":[],"availability":[{"person":"a","groups":["X"],"typo":true}]}
  assert_eq(@moonseat.solve_json(bad).diagnostics[0].code, "invalid_schema")
}

///|
test "shared permitted-domain capacity contradiction is proven without exploring" {
  let p : @moonseat.Problem = {
    people: ["a", "b", "c"],
    groups: [
      { id: "X", capacity: 1, },
      { id: "Y", capacity: 1, },
      { id: "Z", capacity: 1, },
    ],
    together: [],
    apart: [],
    fixed: [],
  }
  let rules : Array[@moonseat.Availability] = [
    { person: "a", groups: ["X", "Y"], },
    { person: "b", groups: ["X", "Y"], },
    { person: "c", groups: ["X", "Y"], },
  ]
  let result = @moonseat.solve_with_availability(p, rules, max_nodes=0)
  assert_eq(result.status.label(), "infeasible")
  assert_eq(result.explored, 0)
  assert_eq(result.diagnostics[0].code, "domain_capacity_exceeded")
  let feasible = @moonseat.solve_with_availability(p, [rules[0], rules[1]])
  assert_eq(feasible.status.label(), "solved")
}
