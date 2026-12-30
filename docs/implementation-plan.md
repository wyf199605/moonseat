# Implementation plan

1. Define API and tests for positive allocation, empty input, invalid references,
   together/apart transitivity, locked-component conflicts, capacity, deterministic
   results and search budget. Observe missing behavior before implementation.
2. Implement input validator and independent assignment verifier. Add proof of
   malformed versus infeasible cases. Test.
3. Collapse together components and implement bounded MRV backtracking with stable
   tie-breaking and exact branch budget; test against brute force for small graphs.
4. Add stable JSON adapter, CLI, 40-person synthetic example, Chinese and English
   documentation, and reproducible validation commands. Run `moon check`,
   `moon test`, `moon fmt`, `moon info` and execute the example through CLI.
5. Review and audit only intended code, commit real development steps and hand off.
