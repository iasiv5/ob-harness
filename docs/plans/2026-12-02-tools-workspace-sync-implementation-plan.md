# rules/03_WORKSPACE.md 工具脚本清单补齐 smoke_diff / smoke_regression 实施计划

## 目标

- 把 `tools/smoke_diff.py` 与 `tools/smoke_regression.sh` 补进 `rules/03_WORKSPACE.md` 第 8 行"工具脚本"清单，条目格式与现有条目一致（一句用途 + 关键边界），消除"目录有脚本、路由清单无条目"的漂移。
- 非目标：
  1. 不改两个脚本本体，不新增任何脚本、测试或构建逻辑。
  2. 不动 `rules/03_WORKSPACE.md` 除"工具脚本"清单行以外的任何内容，不做无关重排。
  3. 不涉及 OpenBMC 内容层（common / platform / customer / project）的任何 recipe、service、config——本次是 harness 仓库自身 product 层的文档同步。

## 架构快照

- `rules/03_WORKSPACE.md` 是 workspace 的目录路由索引（`AGENTS.md`："找文件时，先查 rules/03_WORKSPACE.md，再搜索"）；"工具脚本"清单行逐个收录 `tools/` 下脚本的用途与边界，是脚本被 agent 发现的唯一路由入口。
- 本次是该清单行的一次纯文本同步：在 `coverage_matrix.md` 条目（测试覆盖雷达组合，同为测试基础设施）之后、`reorder.py` 归档说明（保持在清单末尾）之前，插入两个条目。
- 改动形态：单行内插入文本，diff 形态为 1 个文件 1 insertion / 1 deletion。

## 全局约束

以下约束逐字继承自本次派单（用户冒烟任务指令 + cc-fw-lead 核对结论）：

1. 最小改动，只动 `rules/03_WORKSPACE.md` 的"工具脚本"清单行，严禁动脚本本体，严禁无关重排。
2. 条目格式与现有条目一致：一句用途 + 关键边界；用途以两脚本实际内容为准（`smoke_diff.py` docstring、`smoke_regression.sh` 头部注释已全文核对）。
3. 全程禁止 `git push`（含 `--force`）；禁止 `ob build`、`ob dev modify/build/reset/finish`、`ob deploy-to-qemu`、QEMU 起停、真机操作。
4. 实施验证必须包含 `tools/ob_check.sh`（留存真实输出）+ `git diff --stat` / `git status` 改动面核对。
5. 无额外版本下限、依赖限制、平台要求类全局约束；命名规则沿用仓库现状（清单条目格式见 Step 3）。

## 输入工件

- 派单：AST2700 EVB（CC）开发团群消息——用户冒烟任务指令与 cc-fw-lead 核对结论（2026-12-02）。
- `tools/smoke_diff.py` — 用途权威为文件顶部 docstring：smoke suite baseline-diff 只读回归闸门；按 `records[].ar` 配对；pass→fail 与新出现的 fail 判回归；skip/error 不参与；exit 0=放行 / 1=检出回归 / 2=参数或文件错误。
- `tools/smoke_regression.sh` — 用途权威为文件头部注释：α-safe temporal CI 回归闸门编排；baseline/current 为 mktemp 运行时临时产物（ADR-0020 option-1，绝不引入版本管理 per-machine baseline）；probe-only 不拥有 QEMU 生命周期；透传 ob 约定 exit 0/1/2/3；内部调用 `smoke_diff.py`。
- `rules/03_WORKSPACE.md` 第 8 行 — 现"工具脚本"清单行。

现状核实证据（计划撰写时实测，2026-12-02，基线 main @ 389a270）：

- `grep -n 'smoke_diff\|smoke_regression' rules/03_WORKSPACE.md` → 无匹配（rc=1，即两脚本均未收录）。
- `grep -c '五档函数自动化归属清单' rules/03_WORKSPACE.md` → 1（插入锚文本全文件唯一）。
- `grep -c 'reorder\.py' rules/03_WORKSPACE.md` → 1。
- `git rev-parse --short HEAD` → 389a270；`git status --porcelain` → 0 行（working tree 干净）。
- `ls docs/plans/2026-12-02-tools-workspace-sync-implementation-plan.md` → 不存在（本计划路径无冲突）。
- `ls -la tools/smoke_diff.py tools/smoke_regression.sh` → 两文件在场且可执行。

## 文件结构与职责

- Modify: `rules/03_WORKSPACE.md` — 唯一业务改动；"工具脚本"清单行（行首锚 `- 工具脚本：`，全文件唯一）追加两个条目。
- Create: `docs/plans/2026-12-02-tools-workspace-sync-implementation-plan.md` — 本计划本体（先于实施落盘，属本次交付物；最终验证的 `git status` 会看到它为 untracked，属预期）。
- 明确不变：`tools/smoke_diff.py`、`tools/smoke_regression.sh`、`ob`、`lib/*.sh`、`rules/` 其余文件、`tests/.shellcheck-baseline`、任何 know-how 文件。

## 任务清单

### Task 1: 清单行补齐两个条目并跑配套自检

- 目标：在"工具脚本"清单行插入 `smoke_diff.py` 与 `smoke_regression.sh` 两个条目，格式对齐现有条目，并留存全套验证证据。
- 涉及文件：`rules/03_WORKSPACE.md`（唯一业务改动）。
- 接口契约：
  - Consumes: `rules/03_WORKSPACE.md` 第 8 行现清单行原文（Step 3 的"被替换原文"即撰写当时的实际内容，锚文本唯一性已核实在案）；`tools/ob_check.sh` 可在仓库根执行。
  - Produces: 清单行含两脚本条目；working tree 恰好两处变化（modified `rules/03_WORKSPACE.md` + untracked 本计划文档）——产物审核与 Gate 2 证据以该改动面为准。
- 验证范围：条目在场 + 只改该行 + `tools/ob_check.sh` ALL GREEN。

- [ ] Step 1: 改动前确认缺失状态（可观察的"缺失"信号）
- Run: `cd /bmc/iasi/workspace/ob-harness-ast2700-a0 && grep -c 'smoke_diff\.py' rules/03_WORKSPACE.md; grep -c 'smoke_regression\.sh' rules/03_WORKSPACE.md`
- Expected: 输出两行均为 `0`（`grep -c` 无匹配时输出 0 且退出码 1，两条命令用 `;` 连接避免短路，此退出码即"缺失态"，非错误）
- [ ] Step 2: 确认基线与改动前状态
- Run: `cd /bmc/iasi/workspace/ob-harness-ast2700-a0 && git rev-parse --short HEAD && git status --porcelain`
- Expected: HEAD 为 `389a270`（若 main 已前进，停下回报 cc-fw-lead 确认后再动，不自行推进）；`git status --porcelain` 恰好 1 行 `?? docs/plans/2026-12-02-tools-workspace-sync-implementation-plan.md`；出现其他任何脏文件 → 按执行纪律第 4 条停下
- [ ] Step 3: 最小实现——清单行内插入两个条目
- Change: 对 `rules/03_WORKSPACE.md` 做一处文本替换。被替换原文（紧邻片段，全文件唯一，已核实）：

```
+ `coverage_matrix.md` 五档函数自动化归属清单；`reorder.py` 已归档
```

替换为：

```
+ `coverage_matrix.md` 五档函数自动化归属清单；`smoke_diff.py` smoke suite baseline-diff 只读回归闸门（对两份 `ob test-qemu --suite smoke --report` JSON report 按 `records[].ar` 配对，pass→fail 与新出现的 fail 判回归，skip/error 不参与；exit 0=放行 / 1=检出回归 / 2=参数或文件错误）；`smoke_regression.sh` α-safe temporal CI 回归闸门编排（改前/改后两次 smoke suite 时序比对，baseline/current 为 mktemp 运行时临时产物、绝不引入版本管理 per-machine baseline——ADR-0020 option-1；probe-only 不拥有 QEMU 生命周期，透传 ob 约定 exit 0/1/2/3，内部调用 `smoke_diff.py`）；`reorder.py` 已归档
```

- 执行方式：用精确文本替换工具一次完成；替换后除插入段外，该行其余内容（前段 `parse_bitbake_deps.py` 至 `coverage_matrix.md` 条目、后段 `reorder.py` 归档说明及行尾右括号）必须逐字节不变。
- [ ] Step 4: 改动后确认条目在场
- Run: `cd /bmc/iasi/workspace/ob-harness-ast2700-a0 && grep -n 'smoke_diff\.py' rules/03_WORKSPACE.md && grep -n 'smoke_regression\.sh' rules/03_WORKSPACE.md`
- Expected: 各输出恰好 1 行、行号 8，且该行以 `- 工具脚本：` 开头
- [ ] Step 5: 改动面核对
- Run: `cd /bmc/iasi/workspace/ob-harness-ast2700-a0 && git diff --stat && git status --porcelain`
- Expected: `git diff --stat` 恰好 1 行 `rules/03_WORKSPACE.md | 2 +-`（1 file changed, 1 insertion(+), 1 deletion(-)，单行内插入的预期形态）；`git status --porcelain` 恰好 2 行：` M rules/03_WORKSPACE.md` 与 `?? docs/plans/2026-12-02-tools-workspace-sync-implementation-plan.md`；出现 `tests/.shellcheck-baseline` 或任何其他文件 → 按执行纪律第 3/4 条处理，不得算进本任务改动面
- [ ] Step 6: 配套自检（留存真实输出）
- Run: `cd /bmc/iasi/workspace/ob-harness-ast2700-a0 && tools/ob_check.sh 2>&1 | tee /tmp/ob_check_tools_sync.log; echo "exit=${PIPESTATUS[0]}"`
- 环境前提：本步命令含 `${PIPESTATUS[0]}`（bash 特有），需在 bash 下执行（本仓库脚本与 tests 均为 bash 惯例；sh/dash 下取不到真实退出码）
- Expected: 末段输出 `ALL GREEN (PASS=n)`（n 为本环境通过项数），`exit=0`；`/tmp/ob_check_tools_sync.log` 为完整输出备份，回报正文粘贴末段与任何异常段即为留存
- 说明：本任务未改 `ob` / `lib/*.sh` / know-how，ob_check 全部门禁（extract_funcs / surface gates / prompt 文案 / know-how TL;DR / shellcheck baseline / exit-contract / run_all 快速子集 / drift advisory）预期与改动前一致；run_all 快速子集为分钟级，长时间无输出则按执行纪律第 4 条停下
- [ ] Step 7: 可选 checkpoint commit（默认跳过）
- 说明：默认不 commit——working tree 改动直接交产物审核与 Gate 2。仅当 cc-fw-lead 在 Gate 1 批准时明确要求 commit 才执行：`cd /bmc/iasi/workspace/ob-harness-ast2700-a0 && git add rules/03_WORKSPACE.md docs/plans/2026-12-02-tools-workspace-sync-implementation-plan.md && git commit -m "docs: list smoke_diff/smoke_regression in WORKSPACE tool index"`（lead 可改写 message）；严禁 push。

## 执行纪律

1. 开始实现前先复查整份计划与"现状核实证据"；任何断言与仓库现实不符（HEAD 变了、锚文本不再唯一、清单行已被别人改过），立即停下回报 cc-fw-lead，不要猜。
2. 按任务与步骤顺序执行，不无声跳步、不合并步；每完成一步跑该步验证并核对 Expected。任一步骤失败需回退时：`git checkout -- rules/03_WORKSPACE.md`，回到 Step 1 缺失态重新开始。
3. `tools/ob_check.sh` 任一门禁 ✗：先判定是否与本改动相关——本任务只改 `rules/03_WORKSPACE.md`，任何门禁失败都不是本改动直接引起；若 shellcheck 段输出"baseline 自动重生成"（会写 `tests/.shellcheck-baseline`），执行 `cd /bmc/iasi/workspace/ob-harness-ast2700-a0 && git checkout -- tests/.shellcheck-baseline` 还原，回报中注明"基线漂移与本任务无关"，该项不计入本任务改动面。
4. 遇阻塞、重复失败或计划与仓库现实不符：立即停下，回报 cc-fw-lead，附命令与真实输出，不猜不绕。
5. 安全红线（全程有效）：禁止 `git push` / `git push --force`；禁止 `ob build`、`ob dev modify/build/reset/finish`、`ob deploy-to-qemu`、`ob start-qemu` / `ob stop-qemu`、任何 QEMU 起停与真机刷机；禁止删除 `.init-done`、`<machine>.snapshot`、bare mirror。
6. 全部完成后输出修改摘要（改动文件清单、逐项验证命令与真实输出、未验证项显式标注"未验证"）并回报。

## 最终验证

按顺序执行（实施全部完成后）：

1. `cd /bmc/iasi/workspace/ob-harness-ast2700-a0 && grep -c 'smoke_diff\.py' rules/03_WORKSPACE.md && grep -c 'smoke_regression\.sh' rules/03_WORKSPACE.md` → 输出各 1 行、数值均 ≥1（应为 1），退出码 0
2. `cd /bmc/iasi/workspace/ob-harness-ast2700-a0 && git diff --stat && git status --porcelain` → 与 Step 5 预期改动面一致
3. `cd /bmc/iasi/workspace/ob-harness-ast2700-a0 && tools/ob_check.sh` → 末段 `ALL GREEN (PASS=n)`，退出码 0（此次输出的末段粘贴进回报，即为交付证据）
4. 回报 cc-fw-lead：正文含 `git status` / `git diff --stat` 摘要、ob_check 末段真实输出、逐项验证命令与退出码；凡未跑的验证显式写"未验证"。

## 审阅 Checkpoint

- 本计划完成后停在计划审核环节：cc-fw-lead 转 cc-plan-reviewer 审核通过后，停在 Gate 1 等用户拍板；批准前不实施任何业务改动。
