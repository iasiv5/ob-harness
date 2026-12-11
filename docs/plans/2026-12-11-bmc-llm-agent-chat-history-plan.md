# bmc-llm-agent-oss 多轮上下文 `history` 支持实施计划

## 目标

为 `../bmc-llm-agent-oss` 的 `POST /chat` 增加可选 `history` 请求字段，使浏览器端本地存储的历史会话在续聊时能将上文传给 LLM，同时保持 **BMC 侧零会话落盘** 与对旧客户端（不传 `history`）的 100% 向后兼容。

## 架构快照

- **入口文件**：`../bmc-llm-agent-oss/src/server.ts`（`POST /chat` 与 `createAgent`）。
- **核心机制**：`pi-agent-core@1.4.0` 的 `Agent` 构造函数在 `initialState.messages` 不以 `system` 开头时，会自动将 `createInitialSystemMessage(systemPrompt, tools)` 插入索引 0（已核实 `node_modules/@earendil-works/pi-agent-core/dist/agent.js:31-35`）。
- **请求契约**：`POST /chat` 请求体扩展为 `{ message: string, provider?: string, model?: string, history?: Array<{ role: "user" | "assistant", content: string }> }`。
- **上下文保护边界**：
  - `history` 缺省（`undefined`）或为空数组时与现行单轮行为完全等价；
  - `history` 不为 `undefined` 且非数组（包括 `null`、字符串、对象等）时返回 `400 { error: "history must be an array" }`；
  - 精确处理流水线：① 仅保留 `role === "user"` 或 `role === "assistant"` 且 `content` 为非空字符串的条目（过滤 `system` / `toolResult` 等非法角色，防止客户端篡改 system prompt）；② 单条文本超 **8000 字符** 截断并附 `...[truncated]`；③ 仅保留末尾最多 **20 条消息**（约 10 轮）；④ 若总字符超过 **32000 字符**，从最早条目开始丢弃；⑤ **剥离首部孤立 `assistant` 消息**（`while (items[0]?.role === "assistant") items.shift()`），确保截断后传给 Anthropic/兼容端点的首条历史消息必为 `user`；
  - `readJsonBody` 增设 512KB 请求体字节上限（超限返回 `413 { error: "payload too large" }`），防止超大 `history` 冲击 BMC 内存。

## 全局约束

- **BMC 零落盘**：不读写任何会话历史文件到磁盘，所有历史状态完全由请求方（浏览器）持有。
- **不改已有路由与 SSE 协议**：`GET /healthz`、`GET/POST/DELETE /providers` 及 `POST /chat` 的 SSE 事件（`text` / `tool` / `tool_result` / `error` / `done`）语义不变。
- **单文件产物**：`npm run build` 仍仅输出 `dist/agent.mjs`。
- **不自动 `git push`、不自动刷机**。

## 文件结构与职责

| 文件 | 变更类型 | 职责 |
|---|---|---|
| `../bmc-llm-agent-oss/src/server.ts` | 修改 | 新增纯函数 `sanitizeChatHistory(rawHistory, model)` 校验并转换为 `pi-ai` `AgentMessage[]`，在 `createAgent` 中注入 `initialState.messages` |
| `../bmc-llm-agent-oss/tests/server.test.ts` | 修改 | 新增 `POST /chat` 多轮 `history` 透传、非法 `history` 400、过滤 `system` 角色与 20 条上限截断测试 |
| `../bmc-llm-agent-oss/README.md` | 修改 | 在 HTTP API 表中补充 `POST /chat` 可选 `history` 字段说明 |

## 任务清单

### Task 1: 实现 `sanitizeChatHistory` 并接入 `POST /chat`

- **涉及文件**：`../bmc-llm-agent-oss/src/server.ts`
- **Produces**：
  - `sanitizeChatHistory(rawHistory: unknown, model: Model<any>): AgentMessage[]`（类型 `AgentMessage` 来自 `@earendil-works/pi-agent-core`，`Model` 来自 `@earendil-works/pi-ai`；`rawHistory === undefined` 返回 `[]`，非数组含 `null` 抛出校验错；按「过滤非法角色与空内容 → 单条 8000 字符截断 → 取末尾最多 20 条 → 按总计 32000 字符从头部丢弃 → 剥离首部孤立 `assistant`」顺序执行；将 `user` 映射为 `{ role: "user", content, timestamp }`，`assistant` 映射为 `{ role: "assistant", content: [{ type: "text", text }], api: model.api, provider: model.provider, model: model.id, usage: EMPTY_USAGE, stopReason: "stop", timestamp }`）。
  - `readJsonBody` 增设 512KB 字节上限，超限时 `POST /chat` 返回 `413`。
  - `createAgent(providerName, modelOverride?, history?)` 将转换后的历史消息注入 `initialState.messages`。
  - `POST /chat` 校验 `body.history`（`body.history !== undefined && !Array.isArray(body.history)` 返回 `400`），调用 `createAgent(providerName, modelId || undefined, body.history)`。
- **验证命令与预期结果**：
  - `cd ../bmc-llm-agent-oss && npm run typecheck` → exit 0。

### Task 2: 补充多轮 `history` 自动化测试与 README 说明

- **涉及文件**：`../bmc-llm-agent-oss/tests/server.test.ts`、`../bmc-llm-agent-oss/README.md`
- **Consumes**：Task 1。
- **步骤**：
  1. 在 `tests/server.test.ts` 中新增测试：
     - 注入 `streamFn` 捕获传给模型的 `context.messages`（`pi-agent-core@1.4.0` 中 `context` 仅含 `messages`，首条 `context.messages[0]` 为 `{ role: "system", content: SYSTEM_PROMPT }`）：验证带 `[user(h1), assistant(h2)]` 的 `POST /chat` 收到共 4 条消息 `[system, user(h1), assistant(h2), user(current)]`，且 `context.messages[0]` 仍为原始 `SYSTEM_PROMPT`；
     - 传入 `history: "bad"` 与 `history: null` 均返回 `400`；
     - 传入含 `role: "system"` 与 25 条交替历史消息（末尾 20 条若以 `assistant` 开头则首部孤立 `assistant` 被剥离）的数组时，断言 `system` 被过滤、历史条数 ≤ 20 且 `context.messages[1].role === "user"`。
  2. 在 `README.md` 的 `POST /chat` 行补充可选 `history` 说明。
- **验证命令与预期结果**：
  - `cd ../bmc-llm-agent-oss && npm run typecheck && npm run build && npm test` → exit 0，全部测试通过（10+ pass，0 fail）。

## 最终验证

1. `cd ../bmc-llm-agent-oss && npm run typecheck && npm run build && npm test` → exit 0
2. 敏感面扫描 → 0 命中
3. 本地提交（不自动 `git push`）
