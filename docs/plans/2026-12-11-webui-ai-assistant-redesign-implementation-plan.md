# WebUI AI 助手（AiAssistant.vue）重构实施计划

## 目标

在 AST2700 OpenBMC 的 `webui-vue` devtool 工作区中，将 AI 助手页面重构为贴合 OpenBMC IBM Carbon / BootstrapVue 设计体系的 Operate 模式专业控制台，并与 `bmc-llm-agent-oss` 新版 `GET/POST/DELETE /providers` 接口完全联动：

1. 彻底移除 GitHub Copilot 设备码授权 UI 与 `/provider/zhipu`、`/auth/copilot/*` 旧调用，接入通用 10 官方 + 2 自定义 Provider 接口。
2. 以顶部紧凑工作栏 + 右侧滑出抽屉（`<b-sidebar right>`）替代旧的 `b-collapse` 内联设置卡片，支持 12 个 Provider 的分组展示、状态指示、配置表单与连通性验证反馈。
3. 统一全页视觉 token 到 OpenBMC Carbon 色系（`#fff` / `#f4f4f4` / `#d8d8d8` / `#161616` / `#2d60e5` / `#0a7d06` / `#da1416`），以 `@carbon/icons-vue` 替换全部生硬符号（`⌬ / 🛠 / ▲ / ▼`）。
4. 升级空状态与对话流：提供 4 个 BMC 诊断快捷入口、去气泡化的高可读助手输出（含零依赖 XSS 安全轻量格式化：代码块/行内代码/加粗/列表）与结构化工具执行卡片。

## 架构快照

- **目标源码树**：`workspace/openbmc/build/ast2700-a0-default/workspace/sources/webui-vue`（`devtool` 分支）。
- **视觉与组件体系**：Vue 2.6 + BootstrapVue 2.21（含 `<b-sidebar>`）+ `@carbon/icons-vue` 10.28 + OpenBMC SCSS 变量（`src/assets/styles/bmc/helpers/_colors.scss`）；**不新增任何 npm 依赖**，不修改 `package.json` / `package-lock.json`。
- **后端 API 契约（消费 `bmc-llm-agent-oss`）**：
  - `GET /agent/providers` → `{ defaultProvider, defaultModel, providers: [{ id, name, kind, configured, authSource, models, baseUrl?, defaultModel? }] }`
  - `POST /agent/providers/:id` → `{ apiKey?, baseUrl?, model?, verify? }` → `{ ok, saved, smoke: { ok, error?, latencyMs? } }`
  - `DELETE /agent/providers/:id` → `{ ok: true }`
  - `POST /agent/chat` → `{ message, provider, model }`，SSE 事件 `text` / `tool` / `tool_result` / `done` / `error`
  - 任意请求返回 `401` 时触发顶部会话过期横幅并禁用输入。
- **模块化拆分**：新增轻量纯函数工具 `src/views/AiAssistant/formatMessage.js`（XSS 转义 + 围栏代码块 / 行内代码 / 加粗 / 列表渲染），避免将解析逻辑堆进 `AiAssistant.vue`。

## 全局约束

- **零新增 npm 依赖**：不得修改 `package.json` 或 `package-lock.json`（保障 Yocto 离线构建兼容）。
- **路由与鉴权不动面**：保留 `/ai-assistant` 路由挂载在 `AppLayout`、保留同源相对路径 `/agent` 及 `bmcweb` `SESSION` Cookie 鉴权，保留 `webuiSessionExpired` 横幅与禁用输入逻辑。
- **文案与 i18n**：所有新增/修改的用户可见文案均写入 `src/locales/en-US.json` 的 `aiAssistant` 命名空间；**必须保留** `aiAssistant.pageTitle`（被 `AppNavigationMixin.js` 与 `router/routes.js` 引用），移除已废弃的 `copilot*` 与旧 `glm*` 专属键。
- **代码规范与验证边界**：必须通过 `webui-vue` 的 `eslint` 检查与 `./ob dev --machine ast2700-a0-default build webui-vue` 单 recipe 构建；本轮**不重编整包镜像**、**不刷真机**、**不执行 `devtool finish`**（待验收后决定）。
- **编码前前置读物**：动手改 UI 代码前须先读 `~/.claude/skills/impeccable/reference/craft-floor.md`。

## 文件结构与职责

均位于 `workspace/openbmc/build/ast2700-a0-default/workspace/sources/webui-vue/` 下：

| 文件 | 变更类型 | 职责 |
|---|---|---|
| `src/views/AiAssistant/formatMessage.js` | 新增 | 零依赖 XSS 安全轻量格式化器：先做 HTML 实体转义，再解析围栏代码块、行内代码、加粗与无序列表，产出安全 HTML 片段 |
| `src/views/AiAssistant/AiAssistant.vue` | 修改 | 重构模板、脚本与 scoped SCSS：顶部工作栏、右侧 Provider 配置抽屉、引导型空状态 + 4 个 BMC 快捷诊断入口、对话流与结构化工具卡片 |
| `src/locales/en-US.json` | 修改 | 更新 `aiAssistant` 文案键（新增抽屉/自定义端点/快捷诊断文案，移除废弃的 `copilot*` 键） |

## 任务清单

### Task 1: 实现零依赖 XSS 安全消息格式化器 `formatMessage.js`

- **涉及文件**：`src/views/AiAssistant/formatMessage.js`
- **Produces**：导出 `formatAssistantMessage(rawText: string): string` 与 `summarizeToolArgs(tool: string, args: unknown): string`（提取 `run_command` 的 `command`、`read_file`/`write_file` 的 `path`、`read_journal` 的 `unit` 等简洁摘要）。
- **步骤**：
  1. 编写 `escapeHtml` 先转义 `& < > " '`（确保用户输入/日志内容无法注入脚本）。
  2. 解析围栏代码块（`` ```lang\n...\n``` ``）为 `<pre class="md-code"><code>...</code></pre>`，非代码块段解析行内代码（`` `...` ``）、加粗（`**...**`）与简单列表行，保留换行。
  3. 编写 `summarizeToolArgs` 为工具卡片提供一行可读摘要（超长截断至 72 字符）。
- **验证命令与预期结果**：
  - 用 `node --input-type=module` 跑最小断言脚本（验证 `<script>` 被转义、代码块/行内代码正确渲染、`summarizeToolArgs` 正确提取 `command`/`path`）→ exit 0。

### Task 2: 更新 `en-US.json` 国际化词条

- **涉及文件**：`src/locales/en-US.json`（`aiAssistant` 块）
- **Consumes**：无。
- **Produces**：完整的 `aiAssistant.*` 词条集合（覆盖顶部工作栏、右侧配置抽屉、官方/自定义分组、表单字段、验证状态、空状态 4 个 BMC 快捷诊断提示、工具卡片状态、会话过期横幅），**明确保留 `aiAssistant.pageTitle`**，并移除废弃的 `copilot*` 键。
- **步骤**：
  1. 在 `src/locales/en-US.json` 中更新 `aiAssistant` 对象。
  2. 校验 JSON 合法性。
- **验证命令与预期结果**：
  - `node -e 'JSON.parse(require("fs").readFileSync("src/locales/en-US.json","utf8")); console.log("ok")'` → 输出 `ok`，exit 0。

### Task 3: 重构 `AiAssistant.vue`（API 联动 + Carbon Operate 模式 UI）

- **涉及文件**：`src/views/AiAssistant/AiAssistant.vue`
- **Consumes**：Task 1 的 `formatAssistantMessage` / `summarizeToolArgs`、Task 2 的 `aiAssistant.*` 词条、后端 `bmc-llm-agent-oss` 的 `/providers` 与 `/chat` 契约。
- **Produces**：重构后的 `AiAssistant.vue`。
- **步骤**：
  1. 阅读 `~/.claude/skills/impeccable/reference/craft-floor.md` 确认质量底线。
  2. 局部导入组件与图标：
     - `webui-vue/src/main.js` 未全局注册 `SidebarPlugin`，因此在 `AiAssistant.vue` 中**显式局部导入** `import { BSidebar } from 'bootstrap-vue'` 并注册到 `components: { BSidebar, ... }`（沿用仓内 `FormFile.vue` / `Alert.vue` 局部导入模式，不改动 `src/main.js`）。
     - 导入所需 `@carbon/icons-vue` 图标（经验证存在于 `node_modules/@carbon/icons-vue/es/`：`settings/16`、`send/16`、`terminal/16`、`checkmark--filled/16`、`close--filled/16`、`renew/16`、`reset/16`、`view/16`、`view--off/16`、`warning--filled/16`、`trash-can/16`、`chevron--right/16`）。
  3. 重写 `<template>`：
     - 顶部工作栏（`.ai-topbar`）：左侧为可点击的当前 Provider/Model 状态胶囊（绿/灰状态点）；右侧为「新对话」按钮与「模型配置」按钮（带已配置数量标记）。
     - 会话过期横幅（`.session-banner`）：沿用按钮在左防 toast 遮挡的设计，配色统一为 Carbon 警示色。
     - 右侧配置抽屉（`<b-sidebar v-model="drawerOpen" right shadow backdrop width="440px">`）：分「官方内置（10）」与「自定义兼容（2）」两组列表，点击行展开对应精简配置表单（官方：`API Key` 含显隐切换；自定义：`Base URL`、`Model ID`、`API Key（可选）`；二次编辑自定义 Provider 时若未修改 Key 输入框则传 `apiKey: undefined` 保留原 Key，提供显式清除按钮），支持「保存并验证」与「清除」，内联展示验证结果。
     - 空状态（`.ai-empty`）：清晰标题 + 一行能力说明 + 未配置引导条（若无已配 Provider）+ 居中高质感 Composer + 下方 4 个可点击 BMC 诊断快捷卡片（有已配置 Provider 时点击直接填入并发送；无已配置 Provider 时填入输入框并自动打开右侧配置抽屉引导配置）。
     - 对话态（`.ai-conversation`）：用户右对齐紧凑浅灰胶囊；助手去气泡全列宽（`max-width: 72ch`），结构化可折叠工具执行卡片（执行中/成功/失败状态点 + 等宽工具名 + 摘要 + `ms` 耗时）+ `v-html="formatAssistantMessage(msg.text)"`（上方加 `<!-- eslint-disable-next-line vue/no-v-html -->` 抑制 `vue/no-v-html` 警告，安全性由 `formatMessage.js` 实体转义保证）+ 底部粘性 Composer（Provider/Model 选择器优先展示已配置 Provider）。
  4. 重写 `<script>`：抽离统一 `apiFetch(path, options)` 辅助方法，对所有 `/agent/*` 请求（`GET /providers`、`POST /providers/:id`、`DELETE /providers/:id`、`POST /chat`）统一拦截 `401` 并置 `webuiSessionExpired = true`；移除全部 Copilot 轮询与 `zhipu` 硬编码状态。
  5. 重写 `<style lang="scss" scoped>`：使用 OpenBMC Carbon 色系与清晰间距、150–200ms 状态过渡，无生硬半透明灰底。
- **验证命令与预期结果**：
  - 在 `webui-vue` 目录运行 `npx eslint --max-warnings=0 src/views/AiAssistant/AiAssistant.vue src/views/AiAssistant/formatMessage.js` → exit 0，0 error、0 warning。

### Task 4: 执行 `webui-vue` 单 recipe 编译验证

- **涉及文件**：无新增代码改动（验证 Task 1–3 产物）。
- **Consumes**：Task 1–3 完成后的 `webui-vue` 工作区。
- **步骤**：
  1. 在 `webui-vue` 工作区确认 `git status -sb` 仅含预期 3 个文件改动（`package.json` / `package-lock.json` 未被改动）。
  2. 在 `ob-harness-ast2700-a0` 根目录执行 `./ob dev --machine ast2700-a0-default build webui-vue`。
- **验证命令与预期结果**：
  - `./ob dev --machine ast2700-a0-default build webui-vue` → exit 0，webpack 生产构建与 bitbake `do_build` 均成功。

## 执行纪律

- 先在 `webui-vue` 工作区内验证 `eslint`，再走 `./ob dev --machine ast2700-a0-default build webui-vue`。
- 未经用户指令，不执行整包 `./ob build`、不刷真机、不执行 `devtool finish`。

## 最终验证

1. `node` 断言测试 `formatMessage.js` XSS 转义与格式化 → exit 0
2. `npx eslint --max-warnings=0 src/views/AiAssistant/AiAssistant.vue src/views/AiAssistant/formatMessage.js` → exit 0（0 error / 0 warning）
3. `git diff --name-only` 确认未改动 `package.json` / `package-lock.json`
4. `./ob dev --machine ast2700-a0-default build webui-vue` → exit 0
