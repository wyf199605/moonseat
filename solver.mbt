///|
/// Internal normalized instance. An index identifies an indivisible together-component.
priv struct Normalized {
  members : Array[Array[Int32]]
  component_of : Array[Int32]
  lock_group : Array[Int32]
  permitted : Array[Array[Bool]]
  conflict : Array[Array[Bool]]
  degrees : Array[Int32]
  capacity : Array[Int32]
}

///|
fn root(parent : Array[Int32], i : Int32) -> Int32 {
  let mut p = i
  while parent[p] != p {
    p = parent[p]
  }
  p
}

///|
/// Deterministic union: always choose the smaller representative.
fn union(parent : Array[Int32], a : Int32, b : Int32) -> Unit {
  let ra = root(parent, a)
  let rb = root(parent, b)
  if ra < rb {
    parent[rb] = ra
  } else {
    parent[ra] = rb
  }
}

///|
/// Called only after structural validation. Does not mutate the caller's input.
fn normalize(
  problem : Problem,
  availability~ : Array[Availability] = [],
) -> Result[Normalized, Diagnostic] {
  let n = problem.people.length()
  let m = problem.groups.length()
  // Clamp capacities above n: no group can receive more than all people.
  // This avoids overflow in total capacity even with Int::max_value.
  let capacity = problem.groups.map(g => {
    if g.capacity > n {
      n
    } else {
      g.capacity
    }
  })
  let mut total = 0
  for c in capacity {
    total = total + c
  }
  if total < n {
    return Err(
      diagnostic(
        "insufficient_capacity", "Total group capacity is smaller than the number of people",
      ),
    )
  }
  let parent = Array::makei(n, i => i)
  for pair in problem.together {
    let a = find_person(problem, pair.a).unwrap()
    let b = find_person(problem, pair.b).unwrap()
    union(parent, a, b)
  }
  let members : Array[Array[Int32]] = []
  let reverse = Array::make(n, -1)
  let component_of = Array::make(n, -1)
  for i in 0..<n {
    let rep = root(parent, i)
    if reverse[rep] == -1 {
      reverse[rep] = members.length()
      members.push([])
    }
    let c = reverse[rep]
    members[c].push(i)
    component_of[i] = c
  }
  let k = members.length()
  let permitted = Array::makei(k, _ => Array::make(m, true))
  for rule in availability {
    let c = component_of[find_person(problem, rule.person).unwrap()]
    for g, group in problem.groups {
      if !rule.groups.contains(group.id) {
        permitted[c][g] = false
      }
    }
  }
  let lock_group = Array::make(k, -1)
  for lock in problem.fixed {
    let c = component_of[find_person(problem, lock.person).unwrap()]
    let g = find_group(problem, lock.group).unwrap()
    if lock_group[c] >= 0 && lock_group[c] != g {
      return Err(
        diagnostic(
          "conflicting_locks",
          "Together component containing \{lock.person} is fixed to multiple groups",
        ),
      )
    }
    lock_group[c] = g
  }
  let conflict = Array::makei(k, _ => Array::make(k, false))
  let degrees = Array::make(k, 0)
  for pair in problem.apart {
    let a = component_of[find_person(problem, pair.a).unwrap()]
    let b = component_of[find_person(problem, pair.b).unwrap()]
    if a == b {
      return Err(
        diagnostic(
          "same_component_conflict",
          "Apart rule conflicts with together component: \{pair.a}, \{pair.b}",
        ),
      )
    }
    if !conflict[a][b] {
      conflict[a][b] = true
      conflict[b][a] = true
      degrees[a] = degrees[a] + 1
      degrees[b] = degrees[b] + 1
    }
  }
  for i in 0..<k {
    let size = members[i].length()
    let mut fits = false
    for g in 0..<m {
      if permitted[i][g] &&
        (lock_group[i] < 0 || lock_group[i] == g) &&
        capacity[g] >= size {
        fits = true
      }
    }
    if !fits {
      let person = problem.people[members[i][0]]
      return Err(
        diagnostic(
          "component_too_large",
          "No permitted group can fit the component containing \{person} (size \{size})",
        ),
      )
    }
  }
  // Aggregate fixed-load contradictions also require zero search.
  let locked_load = Array::make(m, 0)
  for c in 0..<k {
    let g = lock_group[c]
    if g >= 0 {
      locked_load[g] = locked_load[g] + members[c].length()
      if locked_load[g] > capacity[g] {
        return Err(
          diagnostic(
            "fixed_capacity_exceeded",
            "Fixed components exceed capacity of group \{problem.groups[g].id}",
          ),
        )
      }
      for d in 0..<c {
        if lock_group[d] == g && conflict[c][d] {
          return Err(
            diagnostic(
              "fixed_apart_conflict",
              "Apart components are both fixed to group \{problem.groups[g].id}",
            ),
          )
        }
      }
    }
  }
  // Components with identical candidate sets must fit in their combined
  // capacity. A contradiction here is a proof, not a budget failure.
  let domain_loads : Map[String, Int32] = Map([])
  for c in 0..<k {
    let size = members[c].length()
    let mut total_capacity = 0
    let group_ids : Array[String] = []
    for g in 0..<m {
      if permitted[c][g] &&
        (lock_group[c] < 0 || lock_group[c] == g) &&
        capacity[g] >= size {
        total_capacity = total_capacity + capacity[g]
        group_ids.push(g.to_string())
      }
    }
    let key = group_ids.join(",")
    let already = match domain_loads.get(key) {
      Some(load) => load
      None => 0
    }
    let load = already + size
    if load > total_capacity {
      return Err(
        diagnostic(
          "domain_capacity_exceeded", "Components sharing a permitted group set need more capacity than those groups provide",
        ),
      )
    }
    domain_loads[key] = load
  }
  Ok({
    members,
    component_of,
    lock_group,
    permitted,
    conflict,
    degrees,
    capacity,
  })
}

///|
priv enum SearchOutcome {
  Found
  Exhausted
  Limit
}

///|
priv struct SearchState {
  normalized : Normalized
  assigned : Array[Int32]
  remaining : Array[Int32]
  max_nodes : Int32
  mut explored : Int32
}
/// Return candidate group indices in deterministic best-fit order.

///|
/// Check capacity, fixed group membership and all previously placed conflicts.
fn candidates(state : SearchState, component : Int32) -> Array[Int32] {
  let norm = state.normalized
  let result : Array[Int32] = []
  let size = norm.members[component].length()
  for g in 0..<state.remaining.length() {
    if !norm.permitted[component][g] {
      continue
    }
    if norm.lock_group[component] >= 0 && norm.lock_group[component] != g {
      continue
    }
    if state.remaining[g] < size {
      continue
    }
    let mut ok = true
    for c, placed in state.assigned {
      if placed == g && norm.conflict[component][c] {
        ok = false
        break
      }
    }
    if ok {
      result.push(g)
    }
  }
  result.sort_by((a, b) => {
    let d = state.remaining[a] - state.remaining[b]
    if d == 0 {
      a - b
    } else {
      d
    }
  })
  result
}
/// Backtracking with dynamic minimum remaining values. A branch counts only

///|
/// when actually attempted. If every branch was explored, Exhausted is a proof.
fn search(state : SearchState, placed : Int32) -> SearchOutcome {
  let norm = state.normalized
  if placed == norm.members.length() {
    return Found
  }
  let mut choice = -1
  let mut best : Array[Int32] = []
  for i, current in state.assigned {
    if current >= 0 {
      continue
    }
    let domain = candidates(state, i)
    if domain.length() == 0 {
      return Exhausted
    }
    let better = choice < 0 ||
      domain.length() < best.length() ||
      (
        domain.length() == best.length() &&
        (
          norm.degrees[i] > norm.degrees[choice] ||
          (
            norm.degrees[i] == norm.degrees[choice] &&
            norm.members[i].length() > norm.members[choice].length()
          )
        )
      )
    if better {
      choice = i
      best = domain
    }
  }
  let size = norm.members[choice].length()
  for group in best {
    if state.explored >= state.max_nodes {
      return Limit
    }
    state.explored = state.explored + 1
    state.assigned[choice] = group
    state.remaining[group] = state.remaining[group] - size
    let outcome = search(state, placed + 1)
    match outcome {
      Found => return Found
      Limit => {
        state.assigned[choice] = -1
        state.remaining[group] = state.remaining[group] + size
        return Limit
      }
      Exhausted => {
        state.assigned[choice] = -1
        state.remaining[group] = state.remaining[group] + size
      }
    }
  }
  Exhausted
}
/// Find a complete assignment, prove no assignment exists, or stop at a

///|
/// caller-controlled branch budget. Deterministic for identical ordered inputs.
pub fn solve(problem : Problem, max_nodes~ : Int32 = 100000) -> Report {
  solve_with_availability(problem, [], max_nodes~)
}

///|
/// Solve with per-person allowed group lists. Restrictions are intersected
/// across together-components and multiple entries for the same person.
pub fn solve_with_availability(
  problem : Problem,
  availability : Array[Availability],
  max_nodes~ : Int32 = 100000,
) -> Report {
  let issues = validate_availability(problem, availability)
  if max_nodes < 0 {
    issues.push(
      diagnostic("negative_budget", "Search budget must be nonnegative"),
    )
  }
  if issues.length() > 0 {
    return {
      status: InvalidInput,
      assignments: [],
      explored: 0,
      diagnostics: issues,
    }
  }
  match normalize(problem, availability~) {
    Err(issue) =>
      {
        status: Infeasible,
        assignments: [],
        explored: 0,
        diagnostics: [issue],
      }
    Ok(normalized) => {
      let state : SearchState = {
        normalized,
        assigned: Array::make(normalized.members.length(), -1),
        remaining: normalized.capacity.copy(),
        max_nodes,
        explored: 0,
      }
      match search(state, 0) {
        Found => {
          let assignments = Array::makei(problem.people.length(), i => {
            let group = state.assigned[normalized.component_of[i]]
            let entry : Assignment = {
              person: problem.people[i],
              group: problem.groups[group].id,
            }
            entry
          })
          {
            status: Solved,
            assignments,
            explored: state.explored,
            diagnostics: [],
          }
        }
        Exhausted =>
          failure(
            Infeasible,
            "search_exhausted",
            "Every feasible search branch was ruled out",
            explored=state.explored,
          )
        Limit =>
          failure(
            BudgetExceeded,
            "budget_exhausted",
            "Search stopped at its branch budget; infeasibility is not proven",
            explored=state.explored,
          )
      }
    }
  }
}
