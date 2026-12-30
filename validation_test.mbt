///|
test "JSON assignment verification detects user rearrangements and malformed entries" {
  let problem =
    #|{"people":["a","b"],"groups":[{"id":"X","capacity":2},{"id":"Y","capacity":2}],"together":[],"apart":[{"a":"a","b":"b"}],"fixed":[]}
  let valid =
    #|[{"person":"a","group":"X"},{"person":"b","group":"Y"}]
  let changed =
    #|[{"person":"a","group":"X"},{"person":"b","group":"X"}]
  let typo =
    #|[{"person":"a","group":"X","grop":"Y"}]
  assert_eq(
    @moonseat.check_assignment_json(problem, valid).status.label(),
    "solved",
  )
  let rejected = @moonseat.check_assignment_json(problem, changed)
  assert_eq(rejected.status.label(), "invalid_input")
  assert_true(rejected.diagnostics.any(d => d.code == "apart_violation"))
  assert_eq(
    @moonseat.check_assignment_json(problem, typo).diagnostics[0].code,
    "invalid_schema",
  )
  assert_eq(
    @moonseat.check_assignment_json("{}", valid).diagnostics[0].code,
    "invalid_schema",
  )
}
