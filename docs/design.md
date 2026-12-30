# MoonSeat — bounded constraint group allocation

## Problem

Activity organizers often have tables or classrooms with limited capacity, friends
or assistants who must sit together, people who must remain separate, and reserved
seats that cannot move. A spreadsheet or greedy placement can silently miss a rule,
or report failure even when a valid assignment exists.

## Scope

The library receives opaque person/group IDs, group capacities, pairwise together
and apart constraints, and fixed group assignments. It returns a complete feasible
assignment if found, or a structured status and diagnostic. It does not optimize
soft preferences, solicit personal information, persist user data, or imply that
the first feasible allocation is the "best" social grouping.

## Approaches

- Greedy placement: fast, but cannot prove infeasibility.
- External constraint solver: powerful but introduces native dependencies and
  restricts portable MoonBit consumers.
- **Bounded deterministic backtracking:** chosen. Collapse transitive together
  rules into atomic components (union-find), convert apart rules to component
  conflicts, pre-check contradictions, then dynamically choose the unassigned
  component with fewest compatible groups. Capacity and conflict checks prune
  candidates. Stable tie-breaking makes the result reproducible. Stop before
  trying more branches than the caller-supplied budget; never mislabel timeout as
  infeasibility. Return no partial assignment on failure.

A second, independent verifier checks that each person appears exactly once, no
unknown person/group is assigned, capacities are respected, and every pair/lock
rule holds. This is useful after a human rearranges seats too.

## Constraints and API

- Pure MoonBit library, standard library only. No network or persistence.
- Maximum 256 people, 128 groups; IDs nonempty, unique within their own kind;
  capacity is nonnegative. Zero people and groups is a valid empty instance.
- Pair references and locks must identify declared IDs. Duplicate constraints
  are harmless. Logical contradiction is infeasible, not malformed input.
- `Problem` contains `people`, `groups`, `together`, `apart`, and `fixed`.
- `solve(problem, max_nodes=100000)` returns `Report`; statuses:
  solved / infeasible / invalid_input / budget_exceeded.
- `validate_assignment(problem, assignments)` returns diagnostics (empty means valid).
- CLI accepts a JSON problem argument and optional budget; returns structured JSON
  with exit status 0 solved, 2 invalid, 3 infeasible, 4 budget exceeded.
- All examples use synthetic IDs, not names or personal data.
- Apache-2.0. Reproducible tests and documented limitations.

Repository: <https://github.com/wyf199605/moonseat>.
Module: `wyf199605/moonseat`. The CLI is supported and verified on the native
backend; the library is tested on all compiler targets available in the SDK.
