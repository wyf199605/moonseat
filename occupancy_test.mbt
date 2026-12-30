///|
test "occupancy includes empty groups and preserves declaration and member order" {
  let problem : @moonseat.Problem = {
    people: ["a", "b"],
    groups: [{ id: "Y", capacity: 3, }, { id: "X", capacity: 1, }],
    together: [],
    apart: [],
    fixed: [],
  }
  let result = @moonseat.summarize_assignment(problem, [
    { person: "b", group: "Y", },
    { person: "a", group: "Y", },
  ])
  match result {
    Ok(groups) => {
      assert_eq(groups.length(), 2)
      assert_eq(groups[0].group, "Y")
      assert_eq(groups[0].members, ["a", "b"])
      assert_eq(groups[0].remaining, 1)
      assert_eq(groups[1].group, "X")
      assert_eq(groups[1].members, [])
      assert_eq(groups[1].remaining, 1)
    }
    Err(_) => fail("valid allocation rejected")
  }
  assert_true(
    @moonseat.summarize_assignment(problem, [{ person: "a", group: "Y", }])
    is Err(_),
  )
}
