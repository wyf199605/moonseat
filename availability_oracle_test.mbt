///|
/// Independent oracle: 3 people, 3 groups; enumerate all 27 assignments.
/// No normalization, solver internals, or production validator are used.
fn oracle_available(
  masks : Array[Int32],
  separate : Int32,
  scenario : Int32,
) -> Bool {
  let pairs = [(0, 1), (0, 2), (1, 2)]
  let caps = if scenario == 1 { [2, 1, 1] } else { [1, 1, 1] }
  for candidate in 0..<27 {
    let groups = [candidate % 3, candidate / 3 % 3, candidate / 9]
    let counts = [0, 0, 0]
    let mut ok = true
    for i in 0..<3 {
      let g = groups[i]
      counts[g] = counts[g] + 1
      if (masks[i] & (1 << g)) == 0 || counts[g] > caps[g] {
        ok = false
      }
    }
    // Scenario 1 links a+b; scenario 2 fixes c to group 2.
    if scenario == 1 && groups[0] != groups[1] {
      ok = false
    }
    if scenario == 2 && groups[2] != 2 {
      ok = false
    }
    for i, pair in pairs {
      if (separate & (1 << i)) != 0 && groups[pair.0] == groups[pair.1] {
        ok = false
      }
    }
    if ok {
      return true
    }
  }
  false
}

///|
test "all three-person availability masks match independent enumeration" {
  let people = ["a", "b", "c"]
  let groups = ["X", "Y", "Z"]
  let pairs = [(0, 1), (0, 2), (1, 2)]
  for combination in 0..<512 {
    let masks = [combination % 8, combination / 8 % 8, combination / 64]
    let rules : Array[@moonseat.Availability] = Array::makei(3, i => {
      let allowed : Array[String] = []
      for g in 0..<3 {
        if (masks[i] & (1 << g)) != 0 {
          allowed.push(groups[g])
        }
      }
      { person: people[i], groups: allowed, }
    })
    for separate in 0..<8 {
      let apart : Array[@moonseat.Pair] = []
      for i, pair in pairs {
        if (separate & (1 << i)) != 0 {
          apart.push({ a: people[pair.0], b: people[pair.1], })
        }
      }
      for scenario in 0..<3 {
        let problem : @moonseat.Problem = {
          people,
          groups: Array::makei(3, i => {
            id: groups[i],
            capacity: if scenario == 1 && i == 0 {
              2
            } else {
              1
            },
          }),
          together: if scenario == 1 {
            [{ a: "a", b: "b", }]
          } else {
            []
          },
          apart,
          fixed: if scenario == 2 {
            [{ person: "c", group: "Z", }]
          } else {
            []
          },
        }
        let expected = oracle_available(masks, separate, scenario)
        let report = @moonseat.solve_with_availability(
          problem,
          rules,
          max_nodes=1000,
        )
        assert_eq(
          report.status.label(),
          if expected {
            "solved"
          } else {
            "infeasible"
          },
          msg="masks=\{combination}, apart=\{separate}, scenario=\{scenario}",
        )
        if expected {
          assert_eq(
            @moonseat.validate_assignment_with_availability(
              problem,
              report.assignments,
              rules,
            ).length(),
            0,
          )
          assert_eq(report.assignments.length(), 3)
          for idx, entry in report.assignments {
            assert_eq(entry.person, people[idx])
            assert_true(rules[idx].groups.contains(entry.group))
          }
        } else {
          assert_eq(report.assignments.length(), 0)
        }
      }
    }
  }
}
