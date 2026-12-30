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
