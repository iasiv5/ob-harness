# ob-harness

```raw
      ██████╗ ██████╗ ███████╗ ███╗   ██╗ ██████╗ ███╗   ███╗ ██████╗
     ██╔═══██╗██╔══██╗██╔════╝ ████╗  ██║ ██╔══██╗████╗ ████║██╔════╝ 
     ██║   ██║██████╔╝█████╗   ██╔██╗ ██║ ██████╔╝██╔████╔██║██║      
     ██║   ██║██╔═══╝ ██╔══╝   ██║╚██╗██║ ██╔══██╗██║╚██╔╝██║██║      
     ╚██████╔╝██║     ███████╗ ██║ ╚████║ ██████╔╝██║ ╚═╝ ██║╚██████╗ 
      ╚═════╝ ╚═╝     ╚══════╝ ╚═╝  ╚═══╝ ╚═════╝ ╚═╝     ╚═╝ ╚═════╝ 
     ██╗  ██╗  █████╗  █████╗   ███╗   ██╗ ███████╗ ███████╗ ███████╗ 
     ██║  ██║ ██╔══██╗ ██╔══██╗ ████╗  ██║ ██╔════╝ ██╔════╝ ██╔════╝ 
     ███████║ ███████║ ██████╔╝ ██╔██╗ ██║ █████╗   ███████╗ ███████╗ 
     ██╔══██║ ██╔══██║ ██╔══██╗ ██║╚██╗██║ ██╔══╝   ╚════██║ ╚════██║ 
     ██║  ██║ ██║  ██║ ██║  ██║ ██║ ╚████║ ███████╗ ███████║ ███████║ 
     ╚═╝  ╚═╝ ╚═╝  ╚═╝ ╚═╝  ╚═╝ ╚═╝  ╚═══╝ ╚══════╝ ╚══════╝ ╚══════╝ 
    ┏━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━┓
    ┃      OpenBMC Development Environment · ob-harness · 𝓲𝓪𝓼𝓲      ┃
    ┗━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━┛
```

OpenBMC 固件开发工作台。`ob` CLI 覆盖环境初始化、镜像构建、工作区状态管理、recipe 源码开发和 QEMU 仿真；内置 AI Agent 上下文框架，用 Claude Code、GitHub Copilot 或 DeepSeek Harness 等 Coding Agent 打开仓库即可用自然语言驱动开发任务。

## 开始

> **前提条件**：Linux + `git` + `python3` + 100+ GB 磁盘 + 网络访问 OpenBMC Git 服务器（社区版：[GitHub](https://github.com/openbmc/openbmc.git)）

```bash
git clone https://github.com/iasiv5/ob-harness.git
cd ob-harness
./ob init [machine]  # 初始化 OpenBMC 开发环境
```

## 场景索引

| # | 场景 | 脚本命令 | AI prompt |
|---|------|---------|-----------|
| 1 | 初始化 machine 开发环境 | `./ob init [machine]` | "帮我初始化 romulus 的开发环境" |
| 2 | 构建固件镜像 | `./ob build` | "帮我构建 romulus 的镜像" |
| 3 | 查看工作区状态 | `./ob status` | "看看环境状态" |
| 4 | 排查构建失败或运行异常 | — | "bitbake 编译报错了" |
| 5 | 设计新功能或讨论方案 | — | "帮我设计一个 sensor 监控接口" |
| 6 | 把设计方案拆成可执行任务 | — | "把这个设计拆成任务" |
| 7 | 给仓库添加新的自动化能力 | — | "帮我写一个新的 skill" |
| 8 | 在 QEMU 中启动 BMC 实例 | `./ob start-qemu [machine]` | "在 QEMU 里启动 romulus" |
| 9 | 停止 QEMU 实例 | `./ob stop-qemu [machine\|--all]` | "停掉 romulus 的 QEMU" |
| 10 | recipe 源码开发（改某组件源码） | `./ob dev --machine <m> <modify\|build\|...>` | "帮我改 phosphor-ipmi-host 的源码" |
| 11 | 重建镜像 + 重启 QEMU 做干净验证 | `./ob deploy-to-qemu [machine]` | "改完重新部署到 QEMU 验证" |
| 12 | 对运行中的 QEMU 执行基线探测 | `./ob test-qemu <machine>` | "检查 romulus 的 QEMU 基线" |

> **提示**：不需要记忆上面的 AI prompt。直接用自然语言描述需求，agent 会自动匹配对应的能力。

## 入口 1：AI Agent

用 Claude Code、GitHub Copilot 或 DeepSeek Harness 打开本仓库，在输入框里直接描述需求即可。

### 工作原理

- **Session 启动**：agent 自动读取项目规则（身份、沟通风格、目录路由、技能索引），理解仓库上下文
- **能力路由**：遇到“怎么做 X”时，agent 先查技能索引再行动，而不是凭猜测
- **ob 优先**：所有 OpenBMC 环境动作（初始化、编译、状态、recipe 开发、QEMU 起停和基线探测）统一走 `ob` 这个前门——agent 先查 `./ob --help`，有就走 `./ob <cmd>`，不绕过手撸 bitbake。退出码 `3` 通常表示前置缺失，按提示补前置后重试；`test-qemu` 的退出码 `3` 也可能表示探测中的基础设施错误，需检查连接后重试。
- **质量闭环**：`ob` 的改动由四层测试（protocol / unit / orchestration / integration）+ 质量门禁（exit 契约 / `ob_check` / 覆盖率雷达）兜底，GitHub Actions CI 自动跑。
- **文档落盘**：设计文档和实施计划自动归档到 `docs/`，可追溯可回查
- **记忆积累**：通过 `/ai-heartbeat` 让 AI 持续学习项目变化和团队决策
- **决策公理**：从团队经历中提炼的决策原则，辅助深度分析

入口配置在 `AGENTS.md` 和 `.github/copilot-instructions.md`；共享 skill 以 `.claude/skills/` 为物理来源，Copilot 原生 skill 位于 `.github/skills/`，三家斜杠命令入口（`.claude/commands/`、`.github/skills/`、`.dsh/skills/`）互不引用，适配原则见 `rules/knowhow/bestpractice_16-multi_harness_skill_adaptation.md`。

## 入口 2：ob CLI

不想用 agent？`ob` 可以完全独立运行——**不消耗 token、不需要 agent 参与**，适合确定性的重复操作或想省 token 的场景。支持两种用法：

- **交互式菜单**：不带参数运行 `./ob`，进入命令的交互选择界面
- **CLI 模式**：带参数运行，直接执行指定命令（便于脚本化）

```raw
./ob [command] [options] [arguments]

Commands:
  init         [<machine>]    初始化 OpenBMC 开发环境
  build        [<machine>]    构建已初始化 machine 的镜像（省略则交互选择）
  status                      查看工作区源码绑定状态
  start-qemu   [<machine>]    用已构建的镜像在 QEMU 中启动 BMC
  stop-qemu    [<machine>]    停止运行中的 QEMU 实例
  deploy-to-qemu [<machine>]  重建镜像并重启 QEMU，做干净验证
  test-qemu    [<machine>]    对运行中的 QEMU 实例执行 machine 的 baseline AR 探测
  dev          [--machine <machine>] <list|modify|build|refresh|reset|status|finish>  devtool recipe 源码开发（省略子命令则交互）

Global Options:
  -d, --dry-run         预览操作但不执行
  -v, --verbose         详细输出
  -h, --help            显示帮助

init Options:
  -s, --skip-deps       复用已有 deps.json，跳过依赖解析
  -u, --url <url>       使用自定义 OpenBMC 仓库 URL

start-qemu Options:
  --ssh-port <port>       SSH 端口转发    (默认 2222)
  --redfish-port <port>   Redfish 端口转发 (默认 2443)
  --ipmi-port <port>      IPMI 端口转发    (默认 2623, UDP)
  --http-port <port>      HTTP 端口转发    (无默认，设置即启用)
  --serial-log <path>     串口日志路径     (默认 ~/tmp/qemu-<machine>-serial.log)
  --no-wait               不等待 BMC 就绪
  --force                 不确认直接杀掉已有实例

stop-qemu Options:
  --force                 不确认直接停止
  --all                   停止所有运行中的 QEMU 实例

deploy-to-qemu Options:
  可先检查现有实例并请求确认；镜像构建成功前不会停止或修改 QEMU。
  构建失败不触动现有 QEMU，退出码为 1；用户取消为 2，构建期间实例变化为 3。
  原实例运行时复用其转发端口，除非提供 CLI 端口选项；
  无运行实例时使用默认或环境变量指定的端口启动新实例。

test-qemu Options:
  <machine>               非交互模式必须提供，否则退出 3；TTY 下省略时可从运行实例交互选择
  --suite <name>          仅运行指定 suite 的 AR
  --ar <id>               仅运行指定 AR
  --report <path>         将 JSON 报告写入指定路径
  仅探测，不启动或停止 QEMU；从实例 PID 文件读取 Redfish 端口，不接受端口覆盖。
  非 dry-run 时无运行实例则退出 3；先执行 ./ob start-qemu <machine>。
  --dry-run 只列 AR 及适用性，不要求运行实例或凭据，但仍检查本地 baseline 等前置。
  baseline 按 source label 路由：community 使用 tests/baseline/<machine>，
  custom 使用 contexts/baseline/<machine>；不跨谱系回退。
  AR 结果为 pass / fail / skip / xfail / xpass / error；
  skip / xfail / xpass 不影响退出码，error 为基础设施错误而非基线失败。
  test-qemu 专用退出码：
    0  所有适用 AR 通过（skip / xfail / xpass 不计入失败）
    1  一个或多个适用 AR 失败，表示 BMC 不满足基线，并非工具损坏
    3  前置缺失或探测中发生基础设施错误；检查提示或连接后重试

Exit Codes:
  0   成功（或良性无操作）
  1   失败 — 损坏或用法错误（如未知选项）
  2   用户取消（不算失败）
  3   前置缺失（如 machine 未初始化 / 未构建）；按提示用 ob 补前置后重试
  test-qemu 的特例见上方 test-qemu Options。

Environment Variables (有对应命令行选项时，命令行优先):
  OB_OPENBMC_URL        非交互指定 OpenBMC 仓库 URL（init）
  OB_QEMU_SSH_PORT      SSH 端口覆盖（start-qemu / deploy-to-qemu）
  OB_QEMU_REDFISH_PORT  Redfish 端口覆盖（start-qemu / deploy-to-qemu）
  OB_QEMU_IPMI_PORT     IPMI 端口覆盖（start-qemu / deploy-to-qemu）
  OB_QEMU_HTTP_PORT     HTTP 端口覆盖（start-qemu / deploy-to-qemu）
  OB_QEMU_SERIAL_LOG    串口日志路径覆盖（start-qemu / deploy-to-qemu）
  OB_QEMU_BINARY_URL    自定义 QEMU binary 下载 URL（start-qemu / deploy-to-qemu）
  OB_NPM_REGISTRY       覆盖 npm registry URL（build / deploy-to-qemu；置空可禁用自动检测）
  OB_TQ_USER / OB_TQ_PASSWORD  Redfish 凭据（test-qemu；优先于 ar_probes.yaml）
  OB_TQ_TIMEOUT         每次探测的 HTTP 超时秒数（test-qemu；默认 10）
  IPMI、串口和 Web 凭据变量详见 ./ob test-qemu --help。

Examples:
  ./ob init                          # 列出 machine 交互选择
  ./ob init romulus                  # 初始化 romulus
  ./ob init romulus -d               # 预览初始化
  ./ob init romulus --url https://example.com/openbmc.git
  ./ob build romulus                 # 非交互构建 romulus
  ./ob build romulus -d              # 预览构建
  ./ob start-qemu romulus            # 在 QEMU 中启动 romulus
  ./ob start-qemu romulus --ssh-port 22223
  ./ob stop-qemu romulus             # 停止 romulus 的 QEMU 实例
  ./ob stop-qemu --all               # 停止所有运行中的实例
  ./ob deploy-to-qemu romulus        # 重建 romulus 镜像 + 重启 QEMU（在跑则端口复用）
  ./ob test-qemu romulus --suite smoke  # 对运行中的实例执行 smoke 基线
  ./ob test-qemu romulus --ar SMOKE-03 -v  # 重新探测单个 AR，显示失败详情
  ./ob dev --machine romulus list ipmi           # 搜索匹配 'ipmi' 的 recipe
  ./ob dev --machine romulus modify phosphor-ipmi-host  # devtool modify，输出 srctree
  ./ob dev --machine romulus build phosphor-ipmi-host   # 单 recipe 编译（do_build），exit code 承载结果
  ./ob dev --machine romulus refresh              # 重新生成 recipe 元数据缓存
  ./ob dev --machine romulus reset phosphor-ipmi-host   # 重置 recipe，输出 disposition JSON
  ./ob dev --machine romulus finish phosphor-ipmi-host  # 将补丁落回 layer，输出 JSON
  ./ob dev --machine romulus status               # 列出已修改 recipe，输出 JSONL
  ./ob dev                                        # 交互选择 machine 和子命令（TTY）
```

## 致谢

本项目受 [grapeot (Yan Wang / 鸭哥)](https://github.com/grapeot) 的 [context-infrastructure](https://github.com/grapeot/context-infrastructure) 项目启发并基于其架构思路构建。感谢鸭哥在 AI 上下文工程领域的开创性探索。

## 版本历史

### v1.3 — 开发中 (unreleased)

- `ob` 模块化：单文件拆为 `lib/*.sh` 按职能切分（结构边界从注释锚点转为文件名）；新增 `machine_state` 生命周期状态模块，扩展「固件镜像就绪」状态，`ob status` 据此解释残留产物。
- QEMU launch profile 深模块抽取：SoC 识别 / QB 变量解析 / bootloader 查找收敛为单一入口 `resolve_qemu_launch_profile`，`cmd_start_qemu` 只调这一个（ADR-0007）。
- 构建配置注入：`PREMIRRORS`（GNU→tuna mirror）注入 + local.conf 变量检测改 exit-code 判定（用户显式赋值即接管，ADR-0004/0005）。
- 新增 `ob dev` 命令组：modify / list / refresh / reset / finish / status / build，devtool recipe 源码开发（agent-facing porcelain 契约）。
- 新增 `ob deploy-to-qemu`：image 重建 + QEMU 重启做干净验证，归属 ob 顶层 QEMU 生命周期层（非 ob dev，image 级 vs recipe 级边界，ADR-0011）。
- devtool_* 深模块抽取族：devtool_pick（modified recipe selection）/ devtool_dispatch（relay）/ devtool_porcelain（emit）/ devtool_subcmd（subcommand handler），ADR-0010/0012。
- 新增 `tools/cache_hit_rate.py`（缓存飞轮观测）、`tools/exit_contract.py`（exit 纪律静态断言）、`bestpractice_08-09`、`v06` 概率乘公理。
- Breaking：`openbmc-source.lock` → `openbmc-source.manifest`、`<machine>.lock` → `<machine>.snapshot`（术语见 `GLOSSARY.md`）。
- 接入 DeepSeek Harness：`.dsh/skills/` 桥接 10 个 skill（符号链接至 `.claude/skills/`）+ 4 个斜杠命令；Copilot 命令已改为 `.github/skills/*/SKILL.md`（bestpractice_16）。

### v1.2 — 2026-06-21

- `ob build <machine>` 非交互直构；`start-qemu` 串口登录与只列已构建 machine。
- 退出码契约成文：全部子命令统一 `0`/`1`/`2`/`3`，exit 3 给一行 remedy line，写进 `ob --help`，agent 据此稳定回退。
- `ob` 大重构 + 四层测试体系（protocol/unit/orchestration/integration）+ 覆盖率矩阵与雷达 + `ob_check` 自检；确立 ob-first 约定（ADR 0003）。

### v1.1 — 2026-06-12

- 新增 `ob start-qemu` / `ob stop-qemu`：在 QEMU 中启停 BMC 实例（SoC 自动检测、Jenkins 更新检查、端口与 PID 管理、多架构支持）。

### v1.0 — 2026-06-08

- 首发：`ob init` / `ob build` / `ob status` + 内置 AI Agent 上下文框架。
