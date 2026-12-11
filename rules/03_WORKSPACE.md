# WORKSPACE.md - 目录路由速查

目标：让 AI 每轮 session 都能快速知道"去哪里找/放什么"。**找任何文件前先查这里。**

## 路由规则

### 项目与代码
- 工具脚本：`tools/`（`parse_bitbake_deps.py` 依赖解析；`parse_bitbake_recipes.py` recipe 元数据索引生成（`ob dev refresh` 用，tinfoil 取 PN/layer/SUMMARY 输出 JSONL）；`extract_funcs.py` 只读体检/GAPS+三段检查（ob GAPS + lib header/函数间/footer 纯函数定义）；`exit_contract.py` exit 纪律静态断言——X exit 值 / Y leaf-pure module 叶子纯度（按 basename 配置，权威清单见 exit_contract.py LEAF_EXIT_EXCEPTIONS_BY_BASENAME）/ Z exit-3 remedy；`ob_check.sh` 改 ob/lib/know-how 后一站式配套自检（聚合 extract_funcs/多项 surface gate/know-how 长文件 TL;DR 门禁(ADR-0015)/shellcheck baseline(flat 合成+纯文本)/exit-contract/run_all/know-how TL;DR drift advisory），改完 ob/know-how 必跑；`knowhow_tldr_drift_check.py` know-how TL;DR 漂移 advisory（git diff 结构检测，长文件正文改但 TL;DR 没改→flag 疑似漂移，不阻断，随 ob_check 第 5 项触发）；`cache_hit_rate.py` Claude Code transcript 缓存命中率观测（飞轮健康度，见 bestpractice_08/V6）；`coverage_radar.py`+`trace_collect.sh` 测试覆盖雷达（xtrace 函数级命中，复用 extract_funcs，盲区透明化）+ `coverage_matrix.md` 五档函数自动化归属清单；`smoke_diff.py` smoke suite baseline-diff 只读回归闸门（对两份 `ob test-qemu --suite smoke --report` JSON report 按 `records[].ar` 配对，pass→fail 与新出现的 fail 判回归，skip/error 不参与；exit 0=放行 / 1=检出回归 / 2=参数或文件错误）；`smoke_regression.sh` α-safe temporal CI 回归闸门编排（改前/改后两次 smoke suite 时序比对，baseline/current 为 mktemp 运行时临时产物、绝不引入版本管理 per-machine baseline——ADR-0020 option-1；probe-only 不拥有 QEMU 生命周期，透传 ob 约定 exit 0/1/2/3，内部调用 `smoke_diff.py`）；`reorder.py` 已归档 `tools/archive/`——ob 拆为 `lib/*.sh` 后由文件边界接管 § 分区，不再需要物理重排）
- 测试入口与分层调度：`tests/run_all.sh`（默认跑 protocol/unit/orchestration 的 .sh；`--full` 加 .exp 交互矩阵；`--integration` 加 E2E）；分层目录 `tests/{protocol,unit,orchestration,integration,lib}/`，何时用见 `run_all.sh` 顶部
- 社区机 baseline 数据（随上游分发，`ob test-qemu` 按谱系路由消费——community 谱系只查此处）：`tests/baseline/<machine>/`（`ar_probes.yaml` AR 定义 + `applicability.yaml` 本地适用性 + `runner/` per-machine probe 引擎：`run.sh` 薄 shim + `runner.py` 编排 + `plan.py`/`assemble.py`/`report.py` 函数件 + `probe_redfish.py`；ADR-0025 落点二分 + ADR-0026 谱系路由，术语见 `GLOSSARY.md` baseline / ob test-qemu）
- OpenBMC 环境初始化工具：根目录 `ob`（`./ob init [<machine>]` 一键初始化；`./ob dev [--machine <m>] <list|modify|build|refresh|reset|status|finish>` recipe 源码开发；`./ob deploy-to-qemu [<machine>]` image 级重建 + QEMU 重启做干净验证，与 ob dev build 正交）（环境生命周期动作先走 ob，见 `rules/knowhow/bestpractice_06-ob_first.md`）
- `ob` 模块化主体：`lib/`（`util.sh` 底层工具 / `repo.sh` 仓库解析 / `bitbake_env.sh` BitBake environment one-shot 查询 / `build_env.sh` current-shell 构建环境进入 / `image_build.sh` obmc-phosphor-image 整体构建执行编排（build_env_enter+resolve/apply_npm_registry+bitbake，return rc；ob build/deploy-to-qemu 共享，leaf-pure） / `machine_state.sh` 生命周期状态 / `machine_picker.sh` machine 选择（pick_machine, leaf-pure L3） / `machine_selection_guard.sh` machine selection 前提检测（machine_selection_guard 检测集合非空+交互终端, leaf-pure 横切惯例同 machine_picker.sh） / `machine_resolve.sh` command machine resolution 收口（resolve_command_machine, leaf-pure ADR-0019;消费 guard+pick_machine+is_initialized, return 0/1/2/3） / `init_pipeline.sh` init 流水线 / `commands.sh` cmd_* 编排 / `status_render.sh` ob status 仪表盘呈现层（4 个 status_render_*，纯参数注入 leaf-pure；cmd_status gather→render） / `qemu_launch_profile.sh` QEMU 启动画像决策（ADR-0007）/ `qemu_binary.sh` QEMU binary provisioning（下载/Jenkins/manifest/firmware）/ `qemu.sh` QEMU runtime（端口/PID/hostkey/launch 编排）/ `qemu_instance.sh` QEMU 实例生命周期（list/load/liveness/summarize/clean_stale/stop，leaf-pure L3；is_alive 公开名已退役为私有 _probe_alive，见 ADR-0024） / `qemu_port_reuse.sh` restart 端口复用注入 resolver（resolve_qemu_port_reuse, leaf-pure ADR-0022; 消费旧实例 4 端口 argv, cli_first 注入 QEMU_*_PORT + HTTP none sentinel; start-qemu/deploy-to-qemu 共享; 不含 interactive/check） / `bare_mirror.sh` bare mirror provisioning（一次性 NUL planner + clone/disposition/report state，leaf-pure） / `devtool_modify.sh` devtool modify 执行（leaf-pure） / `devtool_pick.sh` modified recipe selection 交互选择（reset/finish/build TTY 共享选号, 恒返回码 5 态 status_outvar, leaf-pure） / `devtool_build.sh` ob dev build 执行（status-first not-modified 信号 + devtool build，镜像 modify_run；leaf-pure） / `devtool_reset.sh` devtool reset 执行（默认 source-preserving reset + disposition expected 计算 + postcondition 二次 status 验证，leaf-pure） / `devtool_search.sh` recipe 元数据检索/JSONL 缓存/stale 检测（leaf-pure） / `devtool_status.sh` devtool status 底层 devtool_status_run（leaf-pure） / `devtool_workspace.sh` devtool workspace 交互原语 env_exec/parse（leaf-pure） / `devtool_dispatch.sh` cmd_dev 分支共享 failure-relay dev_relay_result（cat/rm stderr + stage/phase/rc verbatim 诊断，服务 modify/status/reset/finish/build；leaf-pure） / `devtool_porcelain.sh` devtool porcelain emit 原语 emit_json/emit_jsonl（校验+原子发布 cat+rm，leaf-pure） / `devtool_finish.sh` devtool finish 执行（落回 recipe 原属 layer + light destination resolver + capture/detect landing 观测，镜像 reset 链 source-preserving，leaf-pure） / `devtool_subcmd.sh` ob dev 二级子命令 dispatcher + handler（`dev_dispatch_subcmd` + `dev_subcmd_*`，ADR-0012，leaf-pure） / `devtool_intake.sh` ob dev 命令入口解析+引导（`dev_intake_argv` 纯 argv 解析 + `dev_intake_tty` TTY 菜单引导，return exit-code 契约 + nameref outvar 回填，ADR-0010/0012，leaf-pure；cmd_dev argv 段 + TTY 段切换为此 module） / `init_intake.sh` ob init 命令入口解析+确认（机器解析决策树 empty/arg 校验/pick/confirm，leaf-pure，return 0/1/2/3；同 devtool_intake 同构；guard 第 3 消费暂缓 ADR-0016） / `qemu_commands.sh` QEMU 命令簇 L1 编排（cmd_start_qemu/cmd_stop_qemu/cmd_deploy_to_qemu/cmd_test_qemu，exit seam；形态对照 devtool_subcmd.sh 的 leaf-pure handler；test-qemu 是 probe-only 不拥有 QEMU 生命周期（内建 smoke suite，见 `GLOSSARY.md` smoke suite / ob test-qemu））；文件边界即 `function semantic layer`，见 `GLOSSARY.md`）
- QEMU instance 并发与 PID ownership：`lib/qemu_instance.sh` 提供 per-machine lifecycle flock（start/stop/deploy/integration 共享）；`lib/qemu.sh` 按唯一 serial socket 认领 daemon PID，并以 tempfile + rename 原子发布 PID manifest。术语见 `GLOSSARY.md` `QEMU lifecycle lock` / `QEMU PID file`。
- OpenBMC 工作区（主仓库、子仓库源码、状态文件）：`workspace/`（整体 gitignore，仅保留 `.gitkeep`）；machine/源码状态在 `workspace/configs/`（`<machine>.snapshot` 依赖快照 + `openbmc-source.manifest` 主仓库归属，术语见 `GLOSSARY.md`）

### 系统与规则
- 可复用技术方案 / Know-how（product，随上游分发）：`rules/knowhow/`（索引见 `rules/05_KNOWHOW_INDEX.md`）
- User know-how（本地定制经验，不回上游）：`contexts/knowhow/`（索引 `contexts/knowhow/07_USER_KNOWHOW_INDEX.md`，gitignore 不入上游；沉淀流程见 `rules/knowhow/workflow_04-manual_sedimentation.md`）
- custom 机 baseline 数据（不回上游，gitignored 内容，`ob test-qemu` 按谱系路由只查此处——custom 谱系下缺失即 exit 3，不回退社区基线）：`contexts/baseline/<machine>/`（结构同 `tests/baseline/<machine>/`；ADR-0025 落点二分 + ADR-0026 谱系路由）
- 核心公理（Axioms）：`rules/axioms/`（索引见 `rules/06_AXIOMS_INDEX.md`）
- 记忆系统：`contexts/memory/`
- 领域术语表（canonical / avoid 用词）：根目录 `GLOSSARY.md`（讨论 machine snapshot / source manifest / exit-code 契约 / function semantic layer 等术语时查阅）
- AI Heartbeat 心跳子系统（PRD、源码、测试、配置）：`periodic_jobs/ai_heartbeat/`
- GitHub Copilot 入口与 hooks：`.github/`（Copilot 原生 command skill 在 `.github/skills/<name>/SKILL.md`，仓库指令在 `.github/copilot-instructions.md`）
- Claude Code/DSH 共享 skill 的单一物理来源：`.claude/skills/`
- Claude Code 仓库级自定义命令：`.claude/commands/`（如 `/ai-heartbeat` 入口）
- DeepSeek Harness 的 skill/斜杠命令发现入口：`.dsh/skills/`（10 个 skill 为指向 `.claude/skills/` 同名目录的相对符号链接，4 个斜杠命令为独立 `.md`；Copilot 对应入口是 `.github/skills/<name>/SKILL.md`。各 harness 入口互不引用，发现机制、rank 覆盖、维护动作见 `rules/knowhow/bestpractice_16-multi_harness_skill_adaptation.md`）
- 设计文档：`docs/specs/`（`/brainstorming` skill 落盘，命名 `<YYYY-MM-DD>-<topic>-design.md`；已批准文档为冻结快照，一般不修改）
- 实施计划：`docs/plans/`（`/writing-plans` skill 落盘，命名 `<YYYY-MM-DD>-<feature>-implementation-plan.md`；已完成文档为冻结快照，一般不修改）
- 独立评审问题台账与核证 log 的 scratch 区（按评审名分目录存放，gitignore 忽略、不入库）：`.dsh-research/`（review-charter 计划/产出评审的台账 `ledger.md` 与核证 log 落点；目录按评审名命名，形如 `<任务名>-plan-review/`、`<任务名>-artifact-review/` 等）

> **如何对待 `docs/` 历史文档（设计文档 + 实施计划）：**
> 1. **定位**：它们是**历史决策记录**，说明“当时为什么这么设计/计划”，不保证与当前代码一致。文档越旧，与现状漂移的概率越高（已出现顶部状态标注过时的实例）。
> 2. **加载方式**：它们**不随 session 自动加载**，且已通过 `.vscode/settings.json` 的 `files.exclude` 排除出资源管理器、文本搜索与语义索引（`semantic_search`/`#codebase`/`grep_search` 默认不命中）。要访问时：先用 `list_dir` 列 `docs/specs/`、`docs/plans/` 枚举文件（`list_dir` 不受 `files.exclude` 影响），再用 `read_file` 按路径主动读取；不要预先通读整个目录。
> 3. **事实优先级**：判断**当前实现或行为**时，以代码、recipe、service、配置、日志为准；`docs/` 只用于回溯设计意图和决策背景。不要因为语义检索命中某篇历史文档，就把其中方案当成现状。
> 4. **定位某主题的最新设计**：同一主题可能有多篇演进文档，优先按文件名日期取最新，并用代码现状交叉验证。

## 命名规则
- 目录和文件名：小写 + 下划线 (snake_case)
- 临时一次性项目：`tmp_<name>/`

## 查找原则

- 先查本表，再搜索。
- 如果问题涉及外部 OpenBMC 源码树，在计划或上下文里明确源码根目录，不要假设它已经在本仓内。

<!-- 随着你的项目增长，在这里添加活跃项目的快捷路由 -->
<!-- 格式：- `romulus bmcweb recipe` → `workspace/src/romulus/bmcweb` (说明) -->