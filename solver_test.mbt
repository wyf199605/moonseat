///|
fn has_bit(value : Int32, index : Int32) -> Bool {
  (value & (1 << index)) != 0
}

///|
/// Independent exhaustive oracle for four people, two groups. It deliberately
/// does not call the production solver or its assignment validator.
fn oracle(
  pairs : Array[(Int32, Int32)],
  together_mask : Int32,
  apart_mask : Int32,
  capacity_x : Int32,
  capacity_y : Int32,
  lock_mode : Int32,
) -> Bool {
  for assignment in 0..<16 {
    let mut nx = 0
    for i in 0..<4 {
      if !has_bit(assignment, i) {
        nx = nx + 1
      }
    }
    if nx > capacity_x || 4 - nx > capacity_y {
      continue
    }
    // Mode 1: A is in X. Mode 2: A in X and D in Y.
    if lock_mode > 0 && has_bit(assignment, 0) {
      continue
    }
    if lock_mode == 2 && !has_bit(assignment, 3) {
      continue
    }
    let mut ok = true
    for i, pair in pairs {
      let same = has_bit(assignment, pair.0) == has_bit(assignment, pair.1)
      if (has_bit(together_mask, i) && !same) ||
        (has_bit(apart_mask, i) && same) {
        ok = false
        break
      }
    }
    if ok {
      return true
    }
  }
  false
}

///|
test "exhaustive small instances match independent brute force" {
  let people = ["a", "b", "c", "d"]
  let pairs = [(0, 1), (0, 2), (0, 3), (1, 2), (1, 3), (2, 3)]
  // All 64 together masks × all 64 apart masks × 3 capacity/lock scenarios.
  for together_mask in 0..<64 {
    for apart_mask in 0..<64 {
      let together : Array[@moonseat.Pair] = []
      let apart : Array[@moonseat.Pair] = []
      for i, pair in pairs {
        if has_bit(together_mask, i) {
          together.push({ a: people[pair.0], b: people[pair.1], })
        }
        if has_bit(apart_mask, i) {
          apart.push({ a: people[pair.0], b: people[pair.1], })
        }
      }
      for scenario in 0..<3 {
        let capacity_x = if scenario == 1 { 1 } else { 2 }
        let capacity_y = if scenario == 1 { 3 } else { 2 }
        let fixed : Array[@moonseat.Lock] = []
        if scenario > 0 {
          fixed.push({ person: "a", group: "X", })
        }
        if scenario == 2 {
          fixed.push({ person: "d", group: "Y", })
        }
        let p : @moonseat.Problem = {
          people,
          groups: [
            { id: "X", capacity: capacity_x, },
            { id: "Y", capacity: capacity_y, },
          ],
          together,
          apart,
          fixed,
        }
        let expected = oracle(
          pairs, together_mask, apart_mask, capacity_x, capacity_y, scenario,
        )
        let r = @moonseat.solve(p, max_nodes=1000)
        assert_eq(
          r.status.label(),
          if expected {
            "solved"
          } else {
            "infeasible"
          },
          msg="together=\{together_mask} apart=\{apart_mask} scenario=\{scenario}",
        )
        if expected {
          assert_eq(@moonseat.validate_assignment(p, r.assignments).length(), 0)
        } else {
          assert_eq(r.assignments.length(), 0)
        }
      }
    }
  }
}

///|
test "40-person practical instance with together apart and fixed constraints" {
  let people = Array::makei(40, i => "p\{i + 1}")
  let p : @moonseat.Problem = {
    people,
    groups: Array::makei(5, i => { id: "table\{i+1}", capacity: 8, }),
    together: [
      { a: "p1", b: "p2", },
      { a: "p2", b: "p3", },
      { a: "p5", b: "p6", },
      { a: "p9", b: "p10", },
      { a: "p18", b: "p19", },
      { a: "p21", b: "p22", },
    ],
    apart: [
      { a: "p1", b: "p5", },
      { a: "p2", b: "p9", },
      { a: "p18", b: "p21", },
      { a: "p4", b: "p7", },
      { a: "p39", b: "p40", },
    ],
    fixed: [
      { person: "p3", group: "table1", },
      { person: "p5", group: "table2", },
      { person: "p22", group: "table4", },
    ],
  }
  let r = @moonseat.solve(p)
  assert_eq(r.status.label(), "solved")
  assert_eq(r.assignments.length(), 40)
  assert_eq(@moonseat.validate_assignment(p, r.assignments).length(), 0)
  let r2 = @moonseat.solve(p)
  assert_eq(r, r2)
}

///|
test "fixed load over capacity is detected without search" {
  let p : @moonseat.Problem = {
    people: ["a", "b"],
    groups: [{ id: "X", capacity: 1, }, { id: "Y", capacity: 1, }],
    together: [],
    apart: [],
    fixed: [{ person: "a", group: "X", }, { person: "b", group: "X", }],
  }
  let r = @moonseat.solve(p, max_nodes=0)
  assert_eq(r.status.label(), "infeasible")
  assert_eq(r.diagnostics[0].code, "fixed_capacity_exceeded")
  assert_eq(r.explored, 0)
}

///|
test "fixed apart conflict detected without search" {
  let p : @moonseat.Problem = {
    people: ["a", "b"],
    groups: [{ id: "X", capacity: 2, }],
    together: [],
    apart: [{ a: "a", b: "b", }],
    fixed: [{ person: "a", group: "X", }, { person: "b", group: "X", }],
  }
  let r = @moonseat.solve(p, max_nodes=0)
  assert_eq(r.status.label(), "infeasible")
  assert_eq(r.diagnostics[0].code, "fixed_apart_conflict")
}

///|
test "duplicate constraints have no effect; self-together is harmless" {
  let p : @moonseat.Problem = {
    people: ["a", "b"],
    groups: [{ id: "X", capacity: 2, }],
    together: [{ a: "a", b: "a", }, { a: "a", b: "b", }, { a: "b", b: "a", }],
    apart: [],
    fixed: [{ person: "a", group: "X", }, { person: "a", group: "X", }],
  }
  let r = @moonseat.solve(p)
  assert_eq(r.status.label(), "solved")
  assert_eq(r.explored, 1)
}

///|
test "self-apart is a contradiction" {
  let p : @moonseat.Problem = {
    people: ["a"],
    groups: [{ id: "X", capacity: 1, }],
    together: [],
    apart: [{ a: "a", b: "a", }],
    fixed: [],
  }
  assert_eq(@moonseat.solve(p).status.label(), "infeasible")
}

///|
test "capacities at Int32 max remain safe" {
  let p : @moonseat.Problem = {
    people: ["a", "b"],
    groups: [
      { id: "X", capacity: 2147483647, },
      { id: "Y", capacity: 2147483647, },
    ],
    together: [],
    apart: [],
    fixed: [],
  }
  assert_eq(@moonseat.solve(p).status.label(), "solved")
}

///|
test "negative budget and oversized instance are invalid" {
  let p : @moonseat.Problem = {
    people: Array::makei(257, i => "p\{i}"),
    groups: [{ id: "X", capacity: 257, }],
    together: [],
    apart: [],
    fixed: [],
  }
  let r = @moonseat.solve(p, max_nodes=-1)
  assert_eq(r.status.label(), "invalid_input")
  assert_true(r.diagnostics.any(d => d.code == "negative_budget"))
  assert_true(r.diagnostics.any(d => d.code == "people_limit"))
}

///|
test "verifier rejects manually rearranged solution violating pair fixed capacity constraints" {
  let p : @moonseat.Problem = {
    people: ["a", "b", "c"],
    groups: [{ id: "X", capacity: 1, }, { id: "Y", capacity: 2, }],
    together: [{ a: "a", b: "b", }],
    apart: [{ a: "a", b: "c", }],
    fixed: [{ person: "a", group: "Y", }],
  }
  let issues = @moonseat.validate_assignment(p, [
    { person: "a", group: "X", },
    { person: "b", group: "Y", },
    { person: "c", group: "X", },
  ])
  assert_true(issues.any(d => d.code == "together_violation"))
  assert_true(issues.any(d => d.code == "apart_violation"))
  assert_true(issues.any(d => d.code == "fixed_violation"))
  assert_true(issues.any(d => d.code == "capacity_exceeded"))
}
