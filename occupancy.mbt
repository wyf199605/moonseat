///|
/// Occupancy of a declared group, including groups with no assigned members.
#derive(Eq, Debug, ToJson)
pub(all) struct GroupSummary {
  group : String
  capacity : Int32
  members : Array[String]
  remaining : Int32
}

///|
/// Summarize only valid complete assignments. Never report misleading
/// occupancy for duplicate, missing or constraint-violating assignments.
pub fn summarize_assignment(
  problem : Problem,
  assignments : Array[Assignment],
) -> Result[Array[GroupSummary], Array[Diagnostic]] {
  let issues = validate_assignment(problem, assignments)
  if issues.length() > 0 {
    return Err(issues)
  }
  let placement : Map[String, String] = Map([])
  for entry in assignments {
    placement[entry.person] = entry.group
  }
  Ok(
    problem.groups.map(group => {
      let members = problem.people.filter(person => {
        placement[person] == group.id
      })
      {
        group: group.id,
        capacity: group.capacity,
        members,
        remaining: group.capacity - members.length(),
      }
    }),
  )
}
