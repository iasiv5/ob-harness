# WebUI AI 助手浏览器本地历史会话实施计划

## 目标

在 AST2700 OpenBMC 的 `webui-vue` devtool 工作区中，为 AI 助手增加**纯浏览器本地存储的历史会话管理**（不写 BMC Flash），同时保持 OpenBMC Carbon Operate 模式的美观与克制，并与后端 `POST /chat` 的可选 `history` 字段联动实现多轮续聊：

1. 所有历史会话存入浏览器 `localStorage`（key `bmc-ai-sessions-v1`，最多保留 **50 条会话**，超额或触发 `QuotaExceededError` 时按 LRU 自动淘汰最旧会话，满额不阻断排障）。
2. 在顶部工作栏左侧新增「历史会话」按钮（带会话条数），点击滑出 **左侧抽屉**（`<b-sidebar left>`，宽 ~320px，与右侧「模型配置」抽屉对称），抽屉顶部常驻清晰容量提示 `仅存本机浏览器 · N / 50 条`，接近/满额（≥45 条）高亮提示可先导出。
3. 支持一键导出：单条会话导出为 **Markdown**（`.md`），抽屉顶部支持「全部导出 JSON」（`.json`），纯前端 `Blob` 下载、零新增 npm 依赖。
4. 刷新页面自动恢复上次打开的会话；切换回任意历史会话后继续发送消息时，自动携带该会话最近 10 轮（最多 20 条）纯文本消息到 `POST /agent/chat` 的 `history` 字段。

## 架构快照

- **目标源码树**：`workspace/openbmc/build/ast2700-a0-default/workspace/sources/webui-vue`（`devtool` 分支）。
- **独立存储模块 `src/views/AiAssistant/sessionStore.js`**：
  - 数据结构：`{ version: 1, activeId: string | null, sessions: Array<{ id, title, createdAt, updatedAt, provider, model, messages: Array<{ role, text, isError?: boolean, tools?: Array<{ tool, summary, args, durationMs, isError }> }> }> }`。
  - 常量：`STORAGE_KEY = 'bmc-ai-sessions-v1'`、`MAX_SESSIONS = 50`、`WARN_THRESHOLD = 45`、`MAX_HISTORY_MESSAGES = 20`。
  - 纯函数导出：`loadSessionsState(storage)`、`saveSessionsState(state, storage)`（含超 50 条截断、`QuotaExceededError` 逐条淘汰最旧会话重试、剩 1 条仍超限或 `SecurityError`/无 `localStorage` 时安全降级不抛异常并返回 `{ ok: false, reason }`）、`createSession(firstUserText, provider, model)`、`deriveSessionTitle(text)`（前 24 字符）、`buildChatHistoryPayload(messages)`（过滤 `streaming: true`、空文本及失败错误占位消息 `isError: true` / `[连接错误]` / `[agent 错误]`，取最近 20 条 `{ role, content }`）、`formatSessionAsMarkdown(session)`、`exportAllSessionsJson(sessions)`。
- **UI/UX 设计（Carbon Operate 模式，延续既有视觉语言）**：
  - 顶部工作栏左侧：「历史会话」按钮（`IconChat` + 文案 + `count-chip`）紧邻当前 Provider/Model 状态胶囊，视觉平衡且不拥挤；右侧保留「新对话」与「模型配置」。
  - 左侧抽屉（`<b-sidebar v-model="historyOpen" left shadow backdrop width="320px" bg-variant="white" text-variant="dark">`）：
    - 顶部配额栏：简洁提示 `仅存本机浏览器 · N / 50 条` + 轻量进度条；≥45 条时切为 Carbon 柔和警示底色 `#fef7e0` + 提示「接近/已达上限，新建将自动清理最旧会话，重要记录可先导出」。
    - 操作行：「新建对话」（主按钮）+「全部导出 JSON」+「清空全部」（二次确认防误删）。
    - 会话列表：按 `updatedAt` 倒序；当前选中项以柔和 `#f4f4f4` 底色 + `#2d60e5` 边框高亮（遵循 `craft-floor.md`，不使用单边竖条）；每条展示标题（单行省略）、相对时间 + 消息数、悬浮/常显的「导出 MD」（`IconDownload`）与「删除」（`IconTrash`）轻量图标按钮。
    - 空列表状态：简洁说明「暂无本地历史会话，发出第一条诊断指令后自动保存」。

## 全局约束

- **零新增 npm 依赖**：不修改 `package.json`、`package-lock.json`、`src/main.js`。
- **复用已验证的 `@carbon/icons-vue` 图标**：`chat/16`、`download/16`、`add/16`、`trash-can/16`（均已核实存在于 `node_modules/@carbon/icons-vue/es/`）。
- **保持 `aiAssistant.pageTitle` 与既有 401 拦截、XSS 格式化、BSidebar 局部导入不变**；本次仅更新 `src/locales/en-US.json`（不触碰 `src/locales/ru-RU.json`）。
- **ESLint 零警告**：`npx eslint --max-warnings=0` 必须通过。
- **本轮验证边界**：`sessionStore.js` Node 单测 + `eslint --max-warnings=0` + `./ob dev --machine ast2700-a0-default build webui-vue`；不自动整包 `./ob build`、不自动刷机、不 `devtool finish`。

## 文件结构与职责

均位于 `workspace/openbmc/build/ast2700-a0-default/workspace/sources/webui-vue/` 下：

| 文件 | 变更类型 | 职责 |
|---|---|---|
| `src/views/AiAssistant/sessionStore.js` | 新增 | `localStorage` 持久化、50 条上限与 LRU 淘汰、`QuotaExceededError` 容错、`history` 载荷构建、Markdown/JSON 导出格式化 |
| `src/views/AiAssistant/AiAssistant.vue` | 修改 | 集成左侧 `<b-sidebar left>` 历史抽屉、顶部入口按钮、会话自动保存/恢复/切换/删除/导出、发送时向 `/agent/chat` 附带 `history` |
| `src/locales/en-US.json` | 修改 | 在 `aiAssistant` 命名空间下新增历史会话、配额提示、导出与清空确认词条 |

## 任务清单

### Task 1: 实现 `sessionStore.js` 并编写 Node 断言验证

- **涉及文件**：`src/views/AiAssistant/sessionStore.js`
- **Produces**：`STORAGE_KEY`、`MAX_SESSIONS`、`WARN_THRESHOLD`、`MAX_HISTORY_MESSAGES`、`loadSessionsState`、`saveSessionsState`、`createSession`、`deriveSessionTitle`、`buildChatHistoryPayload`、`formatSessionAsMarkdown`、`exportAllSessionsJson`。
- **步骤**：
  1. 实现可注入 `storage`（默认安全读取 `window.localStorage`，若抛出 `SecurityError` 或不可用则降级为内存空态）的读写与损坏 JSON 容错；落盘前自动剥离每条消息的运行时 `streaming` 字段，防止刷新后残留闪烁光标。
  2. 实现超 50 条按 `updatedAt` 淘汰最旧会话；若 `setItem` 抛出 `QuotaExceededError`，循环淘汰最旧会话并重试写入，当仅剩 1 条仍超限（或触发 `SecurityError`）时停止循环、不抛未捕获异常，返回 `{ ok: false, evicted, reason }`。
  3. 实现 `buildChatHistoryPayload`（排除 `streaming: true`、空文本、以及 `isError: true` 或仅含 `[连接错误]`/`[agent 错误]` 的失败占位回复，保留末尾最多 20 条 `{ role, content }`）。
  4. 实现 `createSession`、`deriveSessionTitle`、`formatSessionAsMarkdown`（含标题、时间、Provider/Model、每轮对话与工具调用摘要）与 `exportAllSessionsJson`。
- **验证命令与预期结果**：
  - 在 `workspace/openbmc/build/ast2700-a0-default/workspace/sources/webui-vue` 目录下执行 `node --no-warnings --input-type=module` 断言脚本（覆盖 50 条淘汰、`QuotaExceededError` 淘汰与仅剩 1 条终止边界、`SecurityError` 降级、损坏 JSON 恢复、`streaming` 剥离、错误占位过滤与 `buildChatHistoryPayload` 截断、Markdown/JSON 导出）→ exit 0。

### Task 2: 更新 `en-US.json` 词条

- **涉及文件**：`src/locales/en-US.json`（仅改 `en-US.json`，不触碰 `ru-RU.json`）
- **步骤**：
  1. 在 `aiAssistant` 下补充历史抽屉、配额提示、满额警示、单条 MD / 全部 JSON 导出、清空二次确认等词条；保留全部现有键（含 `pageTitle`）。
- **验证命令与预期结果**：
  - `cd workspace/openbmc/build/ast2700-a0-default/workspace/sources/webui-vue && node -e 'JSON.parse(require("fs").readFileSync("src/locales/en-US.json","utf8")); console.log("ok")'` → exit 0。

### Task 3: 在 `AiAssistant.vue` 集成左侧历史抽屉与多轮上下文发送

- **涉及文件**：`src/views/AiAssistant/AiAssistant.vue`
- **Consumes**：Task 1 `sessionStore.js`、Task 2 `en-US.json`、后端 `POST /agent/chat` 可选 `history`。
- **步骤**：
  1. 导入 `IconChat`（`@carbon/icons-vue/es/chat/16`）、`IconDownload`（`download/16`）、`IconAdd`（`add/16`）与 `sessionStore.js`。
  2. 顶部工作栏左侧新增「历史会话」按钮（显示 `sessions.length`）；右侧「新对话」切为空白会话并准备创建新记录。
  3. 新增左侧 `<b-sidebar v-model="historyOpen" left shadow backdrop width="320px" bg-variant="white" text-variant="dark">`：
     - 配额提示区（`仅存本机浏览器 · N / 50 条` + 细进度条 + ≥45 条高亮提示）；
     - 操作栏（新建对话 / 全部导出 JSON / 清空全部两步确认）；
     - 历史会话列表（按更新时间倒序、选中态全边框高亮、单条导出 `.md` 与删除；正在流式输出时禁用切换/删除防止状态竞态）。
  4. 状态与持久化边界：
     - `mounted()` 自动加载 `localStorage` 恢复上次活跃会话（`messages` 已无 `streaming` 标志）；
     - 切换历史会话时**仅切换消息流，不强制覆盖用户当前已选中的 Provider/Model**（仅当该会话记录的 `provider` 在当前已配置列表内且用户尚未手动选择时可优先回填，避免与异步 `loadProviders()` 竞态）；
     - `send()` 发送前先基于当前已有 `messages` 构造 `history = buildChatHistoryPayload(this.messages)` 随 `POST /agent/chat` 发送；遇到 SSE `error` 或连接异常时给对应助手消息标记 `isError: true`，避免下次续聊把报错文案当正常助手回复塞进 `history`；发送后与流式结束时调用 `saveSessionsState` 持久化。
  5. SCSS 严格沿用现有 OpenBMC Carbon 色系与 160ms 过渡，符合 `craft-floor.md`（无单边竖条、无装饰性模糊、完整 hover/focus/disabled 态）。
- **验证命令与预期结果**：
  - `cd workspace/openbmc/build/ast2700-a0-default/workspace/sources/webui-vue && npx eslint --max-warnings=0 src/views/AiAssistant/AiAssistant.vue src/views/AiAssistant/formatMessage.js src/views/AiAssistant/sessionStore.js` → exit 0（0 error / 0 warning）。

### Task 4: 单 recipe 编译验证

- **涉及文件**：无新增改动。
- **验证命令与预期结果**：
  - `git -C workspace/openbmc/build/ast2700-a0-default/workspace/sources/webui-vue status --short` 确认仅含 `src/views/AiAssistant/sessionStore.js`、`src/views/AiAssistant/AiAssistant.vue`、`src/locales/en-US.json`（未改动 `package.json` / `package-lock.json` / `src/main.js` / `src/locales/ru-RU.json`）；
  - 在 `ob-harness-ast2700-a0` 根目录执行 `./ob dev --machine ast2700-a0-default build webui-vue` → exit 0。

## 最终验证

1. `cd workspace/openbmc/build/ast2700-a0-default/workspace/sources/webui-vue && node --no-warnings --input-type=module` 跑 `sessionStore.js` 断言测试 → exit 0
2. `cd workspace/openbmc/build/ast2700-a0-default/workspace/sources/webui-vue && npx eslint --max-warnings=0 src/views/AiAssistant/AiAssistant.vue src/views/AiAssistant/formatMessage.js src/views/AiAssistant/sessionStore.js` → exit 0
3. 在 `ob-harness-ast2700-a0` 根目录执行 `./ob dev --machine ast2700-a0-default build webui-vue` → exit 0
