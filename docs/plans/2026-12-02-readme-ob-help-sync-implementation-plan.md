# README 与 ob 帮助信息同步实施计划

## 目标与边界

将根目录 `README.md` 的命令使用说明与当前 `./ob --help` 对齐，使读者能发现并正确使用 `test-qemu`，理解其退出码以及 `deploy-to-qemu` 的操作边界。归属 **common**：仅改根目录文档，不改 `ob`、`lib/`、测试、recipe、layer、service 或 machine 配置；`ast2700-a0-default` 不需要特殊处理。此计划不执行构建、QEMU、真机操作、commit 或 push。

输入是 2026-12-02 群聊中用户的演练要求及 fw-lead 指定的 README-only 范围；不依赖设计文档。工作目录固定为 `/bmc/iasi/workspace/ob-harness-ast2700-a0`，命令使用 Linux Bash、仓库现有 `python3` 和 `git`。除本节及下述约束外无额外版本或依赖限制。实现前须经 Gate 1 用户批准；当前阶段只写计划。`./ob --help` 是能力清单，`./ob test-qemu --help` 提供该命令细节；两者若与仓库现状或彼此有矛盾，不改 CLI，记录并报告。

## 文件结构与职责

- 创建本计划 `docs/plans/2026-12-02-readme-ob-help-sync-implementation-plan.md`，供评审和实施交接；不覆盖历史计划。
- Gate 1 批准后仅修改 `README.md` 的「场景索引」「入口 1：AI Agent」中退出码概述，以及「入口 2：ob CLI」的命令、选项、退出码、环境变量和示例。保留其他内容与历史版本记录。
- `ob` 及 `lib/*.sh` 为只读事实来源，不纳入修改；不执行 `./ob init/build/deploy-to-qemu/start-qemu/test-qemu` 等环境动作。
- 回滚时只对本任务的 README 修改使用经审阅的反向补丁；不得重置或覆盖他人改动。计划文件是否保留由流程决定。

## 已核实的逐项差异

基线：仓库 HEAD `3e698b8`，工作区当时干净，分支 `main`；`./ob --help` 退出 0。下述行号是定位辅助，以章节和实际输出为准。

| 项 | 帮助输出 | README 当前情况 | 计划动作 |
|---|---|---|---|
| `init`、`build`、`status`、`start-qemu`、`stop-qemu` | 均列于 Commands | `README.md` Commands 均已列出，场景索引均有入口 | 保留；`stop-qemu --all` 已在选项中 |
| `deploy-to-qemu` | Commands 与专门 Options 边界：build 成功后才停止或修改 QEMU；旧实例端口复用、显式 CLI 端口覆盖；取消为 2，构建期间实例漂移为 3 | 命令和示例存在，但缺少上述边界说明 | 在 CLI 区补齐边界 |
| `test-qemu` | Commands、专门 Options、baseline 来源、结果和独立退出码均列出 | 场景索引与 CLI 代码块均缺失 | 增加场景、命令、选项和使用边界 |
| `dev` | `list/modify/build/refresh/reset/status/finish` 七项 | Commands 七项齐全；示例仅 `list/modify/build` | 补 `refresh/reset/finish/status` 示例 |
| 全局及 init 选项 | 全局为 `-d/-v/-h`；`-s/--skip-deps`、`-u/--url` 属于 init | 两个 init 专属选项列在 Global Options 内并注明仅 init | 将它们移到独立 `init Options` |
| start/stop 选项 | 端口、日志、`--no-wait`、`--force`、`--all` 及默认值 | 对应内容均存在 | 保留并核对，不调整含义 |
| 退出码 | 一般契约 0/1/2/3；`test-qemu` 特例：1 表示适用 AR 失败，3 包含前置缺失或探测基础设施错误；skip/xfail/xpass 不改变退出码 | 仅有一般契约，入口 1 将 3 一概说成前置缺失 | 明确特例，避免把 BMC 基线失败误判成工具故障，或把基础设施错误误判成基线失败 |
| 环境变量 | 全局段注明各变量适用命令；`test-qemu` 部分有 Redfish 凭据和超时 | 常规变量均存在但未注明命令范围；缺 `test-qemu` 变量 | 按 help 标明范围，并列出 `OB_TQ_USER`、`OB_TQ_PASSWORD`、`OB_TQ_TIMEOUT`；专门帮助还列 IPMI、console、Web 凭据，注明可查子命令帮助，不写任何凭据值 |
| 示例 | 所有示例使用 `./ob`，含 `test-qemu` 和 dev 七个子命令 | 示例使用 `ob`，缺 `test-qemu` 及四个 dev 示例 | 统一为仓库根目录可运行的 `./ob`，补缺失示例 |

`./ob test-qemu --help` 退出 0。顶层帮助在 Commands 中写 `[<machine>]`，Options 又称 machine 为必需；子命令帮助描述省略时 TTY 可从运行实例选择，非交互则退出 3。这个 help 内部差异不属于 README-only 修复：README 的非交互示例显式指定 machine，并记录该冲突交由 fw-lead；不得擅自改 CLI 或承诺顶层帮助已修正。

## 任务 1：同步 README 命令说明

**Consumes**：上表、`./ob --help` 与 `./ob test-qemu --help` 的现时输出。**Produces**：仅 `README.md` 改动，命令清单覆盖当前八个顶层命令及对应说明。

1. 在仓库根目录重新运行 `./ob --help` 和 `./ob test-qemu --help`；若相较上表输出发生变化，暂停并报告，不按旧事实修改。运行下列命令建立修改前的可观察失败（当前预期 `missing: test-qemu`，进程退出 1；不得忽略其他缺项或多项）：

   ```bash
   python3 -c 'import re, subprocess, pathlib, sys; h=subprocess.check_output(["./ob", "--help"], text=True); r=pathlib.Path("README.md").read_text(); p=r"(?m)^  ([a-z][a-z-]+)\s+(?:\[|<| {2,})"; a=set(re.findall(p, h.split("Commands:\n", 1)[1].split("\nGlobal Options:", 1)[0])); b=set(re.findall(p, r.split("Commands:\n", 1)[1].split("\nGlobal Options:", 1)[0])); print("missing:", ", ".join(sorted(a-b)) or "none"); print("extra:", ", ".join(sorted(b-a)) or "none"); sys.exit(a != b)'
   ```

2. 在 `README.md` 的「场景索引」增加 `./ob test-qemu <machine>` 项；在「入口 2：ob CLI」的 Commands 增加该命令。说明它仅对已运行实例执行 baseline AR 探测、不启动或停止 QEMU；`--dry-run` 无需实例，但仍需本地 baseline 等前置。说明 `--suite <name>`、`--ar <id>`、`--report <path>`；列 `pass/fail/skip/xfail/xpass/error`，说明 `skip/xfail/xpass` 不影响退出码，`error` 属基础设施错误。baseline 按 source label 分别来自 `tests/baseline/<machine>` 或 `contexts/baseline/<machine>`，不跨谱系回退。给出显式 machine 的 `./ob test-qemu romulus --suite smoke` 和 `./ob test-qemu romulus --ar SMOKE-03 -v` 示例。
3. 按上表调整 `init Options`、`deploy-to-qemu` 边界、test-qemu 专用退出码与环境变量、入口 1 的 exit 3 概述，以及示例前缀和 dev 四个缺失示例。保持已有选项及默认值；除凭据变量名称外不写凭据。`deploy-to-qemu` 不在构建成功前停止或修改 QEMU，不表示构建前绝不检查实例或询问确认。对于帮助中未明确的组合行为不作推断。
4. 重跑步骤 1 的 Python 比较命令；预期 `missing: none`、`extra: none`、退出 0。然后运行：

   ```bash
   ./ob --help
   ./ob test-qemu --help
   git --no-pager diff --check
   git --no-pager diff -- README.md
   ```

   预期两个帮助均退出 0，`diff --check` 退出 0、无输出。人工逐项对照上表与输出，确认八个命令、选项归属、边界、每种退出码、变量范围及示例与帮助一致；特别检查 `test-qemu` 特例和顶层帮助中 machine 描述的既有冲突未被掩盖。文本比较只验证命令集合，不替代语义核查。

## 最终验证与执行纪律

开始实现前先批判性复查计划；发现缺项、矛盾、命名不一致、无效命令或基线变化则先修计划并重新审阅。按顺序执行，不无声跳步或改变目标；任务完成即运行其验证。遇阻塞、重复失败或仓库现实不符立即停止并说明，不猜。当前基线在 `main`，未获用户明确同意前不开始实现。完成后再次执行 `git --no-pager diff --check`、`git --no-pager status --short`、`git --no-pager diff --stat` 和 `git --no-pager diff -- README.md`，确认除计划与预期 README 改动外无本任务意外改动；对他人的已有或并发变动只报告，不覆盖。输出实际命令、退出码、关键结果、改动摘要与未验证项。

本任务是文档修改，不运行构建、QEMU 或真机验证；既不修改 `ob`、`lib/*.sh` 或 know-how，也不要求 `tools/ob_check.sh`。禁止提交和推送；等待独立审核及 Gate 1 用户拍板后才允许实施。
