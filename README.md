# MoonSeat · 约束式分组与排桌

[English summary](#english-summary) · [设计说明](docs/design.md) · [开发计划](docs/implementation-plan.md)

组织聚餐、活动或课堂分组时，经常既要安排有限的座位，又要让某些人同组、某些人分开，还要照顾已经固定的座位。手动表格容易漏掉约束；只用贪心分配，也可能在明明有解时卡住。

MoonSeat 是完全使用 MoonBit 编写的小型约束求解库及命令行工具。无需数据库、第三方求解器或网络；输入使用不含个人信息的任意 ID。

## 快速运行

需要 [MoonBit 官方工具链](https://www.moonbitlang.com/download/)（实测 Moon 0.1.20261218，moonc v1.0.0-rc3+59b6157b9）。当前版本从源码运行，未发布 Mooncakes 包。

```sh
git clone https://github.com/wyf199605/moonseat
cd moonseat
moon check
moon test --target native
moon run cmd/main -- "$(cat examples/classroom.json)"
```

输入是一个 JSON 对象（基础五个字段必填；即使约束为空也要传空数组，availability 可选）：

```json
{
  "people": ["a", "b", "c", "d"],
  "groups": [
    {"id": "X", "capacity": 2},
    {"id": "Y", "capacity": 2}
  ],
  "together": [{"a": "a", "b": "b"}],
  "apart": [{"a": "a", "b": "c"}],
  "fixed": [{"person": "b", "group": "Y"}]
}
```

例如 a、b 同组；a、c 分组；b 固定在 Y。运行结果如下：

```json
{"status":"solved","assignments":[{"person":"a","group":"Y"},{"person":"b","group":"Y"},{"person":"c","group":"X"},{"person":"d","group":"X"}],"explored":3,"diagnostics":[]}
```

较大的例子：40 人、5 桌、每桌 8 人，有多个同桌、分桌及固定桌约束（所有 ID 是合成数据）。

```sh
moon run cmd/main -- "$(cat examples/banquet40.json)"
moon run cmd/main -- "$(cat examples/unsatisfiable.json)"
moon run cmd/main -- "$(cat examples/classroom.json)" 0
```

这三个命令分别展示可行分配、已证明无解及搜索预算耗尽。后两个返回非零退出码，这是预期行为。

## 检查手工调整

已有排桌结果也可以单独验证，无需再次求解。传入原始问题 JSON 和调整后的分配数组：

```sh
moon run cmd/main -- --check "$(cat examples/classroom.json)" '[{"person":"a","group":"Y"},{"person":"b","group":"Y"},{"person":"c","group":"X"},{"person":"d","group":"X"}]'
```

符合所有约束返回 `solved` 和 0 个探索分支；不合法的分配返回 `invalid_input`、退出码 2 和相应约束诊断。不会自动修改原始分配。

## 桌位占用清单

对同一组问题与合法分配，用 `--summary` 替换 `--check` 可输出每桌成员、容量、剩余座位，包括空桌。输出数组按照输入的组顺序排列，成员按照原始人员顺序排列，不受分配数组排序影响。不合法时返回诊断、退出码 2，不输出误导性统计。

## 改派预览

活动临时变化时，`--move '<problem JSON>' '<assignment array JSON>' person target_group` 可以尝试将指定成员及其所有传递性同组成员整体迁移。如果容量、分开或固定座位规则冲突，会返回相关诊断且不会修改原来的分配。不进行搜索，不会为了移动一位成员而擅自移动其他人。

两桌都坐满时，单独移动可能不可行。可用 `--swap '<problem JSON>' '<assignment array JSON>' person_a person_b` 原子交换两位参与者的完整同组组件；全部约束在交换后的分配上一次性验证，失败仍保留原来的分配。

## 接口

| 公共函数 | 作用 |
| --- | --- |
| `solve(problem, max_nodes=100000)` | 结构化约束输入，完整解或失败报告 |
| `validate_problem(problem)` | 结构性输入检查，不尝试判定可行性 |
| `preview_swap(problem, assignments, person_a, person_b)` | 原子交换两个完整同组组件 |
| `preview_swap_json(...)` | JSON 版本的交换预览 |
| `preview_move(problem, assignments, person, target_group)` | 不修改原分配的同组成员改派预览 |
| `preview_move_json(...)` | JSON 版本的改派预览 |
| `summarize_assignment(problem, assignments)` | 合法分配的成员与剩余容量清单 |
| `summarize_json(problem_json, assignments_json)` | JSON 版本的占用清单 |
| `check_assignment_json(problem_json, assignments_json)` | 对已有分配 JSON 进行独立校验 |
| `validate_assignment(problem, assignments)` | 独立验证分组结果，也可检查人工调整后的结果 |
| `solve_json(input, max_nodes=100000)` | 严格解析 JSON 再求解 |
| `report_json(report)` | 生成稳定的 JSON 状态与分配结果 |

主要类型：`Problem`、`Group`、`Pair`、`Lock`、`Assignment`、`Report`、`Diagnostic`、`Status`。可查看 [测试用例](allocator_test.mbt) 获取直接调用示例。

| 状态 | CLI 退出码 | 含义 |
| --- | ---: | --- |
| `solved` | 0 | 已找到满足全部约束的分配 |
| `invalid_input` | 2 | 输入结构、引用、类型或参数错误 |
| `infeasible` | 3 | 预检或完全搜索已经证明无解 |
| `budget_exceeded` | 4 | 已耗尽分支预算，不能据此判断无解 |

报告中的 `explored` 是尝试过的分配分支数，不是时间毫秒数。失败报告的 assignments 为空；diagnostics 提供稳定的机器可读 code 与人类可读 message。

## 可用组限制

特定参与者只能去部分桌组时，可调用 `solve_with_availability(problem, availability, max_nodes=100000)`，每条限制为 `{person: "a", groups: ["X", "Y"]}`。没有限制的人可以去任何组；空列表表示没有可用组。重复限制与同组成员的限制按交集计算，无法满足任何共同可用组为无解；未声明的人或组是无效输入。用 `validate_assignment_with_availability` 独立检查这个额外条件。原来的 `Problem` 与 `solve` 接口保持不变。

JSON 形式支持可选 `"availability": [{"person":"a","groups":["X","Y"]}]`。在求解、检查、占用统计与改派预览入口均校验此条件，不会在人工调整时丢失限制。示例：

```sh
moon run cmd/main -- "$(cat examples/availability.json)"
```

## 算法与边界

1. 先验证 ID、容量、约束引用及列表上限；严格 JSON 拒绝重复、未知或缺失的字段。
2. 使用并查集合并具有传递性的同组约束；把分组限制转换为合并组件之间的冲突。
3. 预先识别总容量不足、组件内互斥、固定组冲突等逻辑矛盾；若共享同一可用组集合的组件人数超过这些组总容量，也能在零搜索分支时证明无解。
4. 有界回溯优先选择候选组最少的组件，使用确定性的次序，再按剩余可用容量选择候选组。全部搜索分支失败才报告已证明无解。

支持最多 256 人、128 组，容量非负，同组和分组可以重复。空实例有效；每个人恰好一组。相同输入及预算会返回稳定结果，输入次序变化可能产生另一个合法解。默认预算 100,000 个分支，可以调整；这是分支数量的上限而非运行时间保证。最坏情况仍为指数复杂度。

MoonSeat 不追求软偏好、社交公平或全局最优；不存储用户数据；不是需要替代人工确认的自动排班产品。真实场景请用匿名 ID 并在最终分配前复核约束。

## 测试

```sh
moon version --all
moon check --deny-warn
moon test --target native
moon test --target all
bash scripts/smoke.sh
```

单元测试覆盖多种冲突、确定性、严格 JSON、验证器、搜索预算与整数上界。两组独立穷举对照包含 12,288 个 4 人基础约束实例及 12,288 个 3 人可用组实例，与独立枚举算法比较状态；还有 40 人案例。命令行 smoke 测试使用 Python 3 独立验算所有人员、容量及约束，并检查退出码，同时覆盖可用组、已分配检查、占用清单、改派和交换。

## English summary

MoonSeat is a dependency-free MoonBit library and native CLI for assigning
people to finite-capacity groups under hard together, apart and fixed-placement
constraints. It uses union-find, constraint normalization and deterministic,
budgeted backtracking, plus an independent assignment validator. Its output
distinguishes malformed input, proven infeasibility and an exhausted search
budget. It never returns partial assignments as solutions.

Use the commands above; the CLI takes one JSON string argument and an optional
nonnegative integer branch budget. All examples contain synthetic identifiers.
This is a first-feasible solver, not a soft-preference optimizer. Maximum input
sizes are 256 people and 128 groups, with exponential worst-case search.

License: Apache-2.0.
