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
