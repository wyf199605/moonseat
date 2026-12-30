///|
test "move preview follows transitive together rules and rejects invalid changes" {
  let p : @moonseat.Problem = {
    people: ["a", "b", "c", "d"],
    groups: [
      { id: "X", capacity: 3, },
      { id: "Y", capacity: 4, },
      { id: "Z", capacity: 3, },
    ],
    together: [{ a: "a", b: "b", }, { a: "b", b: "c", }],
    apart: [{ a: "c", b: "d", }],
    fixed: [{ person: "d", group: "Y", }],
  }
  let initial = @moonseat.solve(p).assignments
  let copy = initial.copy()
  let moved = @moonseat.preview_move(p, initial, "b", "Z")
  assert_eq(moved.status.label(), "solved")
  assert_true(moved.assignments.filter(a => a.group == "Z").length() == 3)
  assert_eq(initial, copy)
  let rejected = @moonseat.preview_move(p, initial, "a", "Y")
  assert_eq(rejected.status.label(), "invalid_input")
  assert_true(rejected.diagnostics.any(d => d.code == "apart_violation"))
  assert_eq(rejected.assignments.length(), 0)
  assert_true(
    @moonseat.preview_move(p, initial, "d", "Z").diagnostics.any(d => {
      d.code == "fixed_violation"
    }),
  )
  assert_eq(
    @moonseat.preview_move(p, initial, "a", "ghost").diagnostics[0].code,
    "unknown_group",
  )
}

///|
test "swap preview exchanges whole components between full groups atomically" {
  let p : @moonseat.Problem = {
    people: ["a", "b", "c", "d"],
    groups: [{ id: "X", capacity: 2, }, { id: "Y", capacity: 2, }],
    together: [{ a: "a", b: "b", }, { a: "c", b: "d", }],
    apart: [{ a: "a", b: "c", }],
    fixed: [],
  }
  let initial : Array[@moonseat.Assignment] = [
    { person: "a", group: "X", },
    { person: "b", group: "X", },
    { person: "c", group: "Y", },
    { person: "d", group: "Y", },
  ]
  assert_eq(
    @moonseat.preview_move(p, initial, "a", "Y").status.label(),
    "invalid_input",
  )
  let swapped = @moonseat.preview_swap(p, initial, "a", "d")
  assert_eq(swapped.status.label(), "solved")
  assert_eq(swapped.assignments[0].group, "Y")
  assert_eq(swapped.assignments[1].group, "Y")
  assert_eq(swapped.assignments[2].group, "X")
  assert_eq(swapped.assignments[3].group, "X")
  assert_eq(initial[0].group, "X")
  let locked = { ..p, fixed: [{ person: "b", group: "X", }], }
  let rejected = @moonseat.preview_swap(locked, initial, "a", "d")
  assert_eq(rejected.status.label(), "invalid_input")
  assert_true(rejected.diagnostics.any(d => d.code == "fixed_violation"))
  let same = @moonseat.preview_swap(p, initial, "a", "b")
  assert_eq(same.assignments, initial)
  assert_eq(
    @moonseat.preview_swap(p, initial, "a", "unknown").status.label(),
    "invalid_input",
  )
}

///|
test "swap JSON rejects a swap that would violate availability" {
  let p =
    #|{"people":["a","b"],"groups":[{"id":"X","capacity":1},{"id":"Y","capacity":1}],"together":[],"apart":[],"fixed":[],"availability":[{"person":"a","groups":["X"]}]}
  let initial =
    #|[{"person":"a","group":"X"},{"person":"b","group":"Y"}]
  let rejected = @moonseat.preview_swap_json(p, initial, "a", "b")
  assert_eq(rejected.status.label(), "invalid_input")
  assert_true(rejected.diagnostics.any(d => d.code == "availability_violation"))
}
