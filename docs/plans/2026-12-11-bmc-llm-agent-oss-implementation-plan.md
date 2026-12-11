# bmc-llm-agent-oss 开源后端重构实施计划

## 目标

在独立、干净的新仓库 `bmc-llm-agent-oss`（本地路径 `../bmc-llm-agent-oss`，与 `ob-harness-ast2700-a0` 同级于 workspace 根目录下）中构建可开源的 OpenBMC 端侧 LLM Agent 后端服务：

1. 彻底移除 GitHub Copilot OAuth 设备码授权链路及 `dist/github-copilot.js` lazy-loader shim，生成自包含单文件 `dist/agent.mjs`。
2. 内置 10 个纯 API-Key 官方 Provider（`zai-coding-cn` 默认、`deepseek`、`openai`、`anthropic`、`google`、`openrouter`、`kimi-coding`、`moonshotai-cn`、`minimax-cn`、`qwen-token-plan-cn`）+ 2 个自定义兼容入口（`openai-compatible`、`anthropic-compatible`）。
3. 统一 Provider 管理接口为 `GET /providers`、`POST /providers/:id`、`DELETE /providers/:id`，保持 `GET /healthz` 与 `POST /chat`（SSE）协议稳定，并下线旧路由 `/provider/zhipu`、`/provider/status`、`/models` 与 `/auth/copilot/*`。
4. 采用三文件配置分离（只读 `config.json`、0600 `credentials.json`、0600 `custom-providers.json`），兼容旧 `defaultProvider: "zhipu"` 别名并静默忽略废弃的 `copilotModel` 与 `zhipuProtocol`。
5. 按 Apache-2.0 开源规范提供 `LICENSE`、`README.md`（含显式安全边界说明）、`config.example.json` 及不依赖外网真实凭据的自动化测试套件。

## 架构快照

- **运行时与构建**：Node.js 22+（ESM）、TypeScript 5.6+、esbuild 0.25+；依赖 `@earendil-works/pi-agent-core@1.4.0` 与 `@earendil-works/pi-ai@1.4.0`。
- **HTTP 服务**：Node 内置 `node:https`（支持 `certFile`/`keyFile` 自签证书）或 `node:http`（仅当 `certFile`/`keyFile` 均为空时用于本地/测试模式）；鉴权顺序为本机 `bmcweb:443` `SESSION` Cookie 校验优先，`Bearer token`（若配置）兜底。
- **Provider 注册表（`src/providers.ts`）**：集中声明 10 个官方 Provider 元信息（id、显示名、分类 `official`、工厂函数）和 2 个自定义 Provider（`openai-compatible` / `anthropic-compatible`，分类 `custom`，运行时通过 `createProvider` + `openAICompletionsApi()` / `anthropicMessagesApi()` + `CustomProviderStore` 动态构造）。
- **配置与存储（`src/config.ts`、`src/credential-file-store.ts`、`src/custom-provider-store.ts`）**：
  - `config.json`（只读）：`port`、`token`、`certFile`、`keyFile`、`defaultProvider`（`"zhipu"` 映射为 `"zai-coding-cn"`）、`model`、`corsOrigin`。
  - `credentials.json`（0600）：各 provider 的 `Credential`（`{ type: "api_key", key }`）。
  - `custom-providers.json`（0600）：自定义 provider 的 `{ baseUrl, model }`。
- **连通性探测**：`POST /providers/:id` 默认 `verify: true`，通过 `pi-ai` `models.completeSimple` 发起最小探测（传入 `{ maxTokens: 4, signal: AbortSignal.timeout(20_000) }`），**显式判定 `msg.stopReason === "error"`**（`pi-ai@1.4.0` 走 `lazyStream`，auth/HTTP/超时错误会 resolve 为 `stopReason: "error"` 与 `errorMessage` 而非 reject）；探测失败仍保留已写入配置，并在响应 `{ ok: true, saved: true, smoke }` 中返回真实错误原因。支持请求体 `verify: false` 跳过探测。
- **自定义端点无 Key 支持**：`openai-compatible` / `anthropic-compatible` 允许 `apiKey` 留空（如内网 Ollama/vLLM），此时视为已配置，调用 `pi-ai` 时注入占位 Key（`"no-key"`）避免客户端空 Key 拒发。

## 全局约束

- **许可协议**：Apache-2.0（`package.json` `"license": "Apache-2.0"` + 根目录 `LICENSE`）。
- **仓库隔离**：新建本地目录 `../bmc-llm-agent-oss` 并初始化全新 git 历史；**严禁**复制私有仓库的 `.git`、`credentials.copilot.json`、`spikes/`、`deploy.sh` 等环境特定文件；**严禁**自动 `git push`。
- **零本机敏感信息**：仓库内不得出现任何真实凭据、内网 IP/端口或个人主机绝对路径。
- **单文件部署契约**：`npm run build` 产出 `dist/agent.mjs`（ESM，target `node22`，自包含，不生成 `dist/github-copilot.js`）。
- **执行环境前提**：命令在 Linux bash + Node.js 22+ 环境下执行；测试使用 Node 内置 `node:test` + `node:assert/strict`，由 `esbuild` 将 `tests/*.test.ts` 编译到独立目录 `dist-test/`（已加入 `.gitignore`）后执行 `node --test dist-test/*.test.mjs`（不依赖 `tsx`，规避 Node 原生 TS 剥离对 NodeNext `.js` 后缀解析的限制）。

## 文件结构与职责

新仓库 `../bmc-llm-agent-oss/` 完整文件布局：

| 文件 | 职责 |
|---|---|
| `package.json` | 包元信息（Apache-2.0）、依赖（`pi-agent-core` / `pi-ai` / `esbuild` / `typescript`）、脚本（`build`、`typecheck`、`test`） |
| `tsconfig.json` | TypeScript 编译配置（ESM / NodeNext / strict） |
| `build.mjs` | esbuild 构建脚本，产出单文件 `dist/agent.mjs`（以及测试入口构建能力） |
| `.gitignore` | 忽略 `node_modules/`、`dist/`、`dist-test/`、`*.local.json`、`credentials*.json`、`custom-providers*.json` |
| `LICENSE` | Apache License 2.0 全文 |
| `README.md` | 架构概览、支持的 10+2 Provider、HTTP API 契约、构建与 OpenBMC 部署指引、显式安全边界说明 |
| `config.example.json` | 不含敏感信息的配置示例 |
| `src/config.ts` | 只读加载 `config.json`；`zhipu`→`zai-coding-cn` 别名归一化；忽略废弃字段 |
| `src/credential-file-store.ts` | 0600 文件版 `FileCredentialStore`（串行队列读写 `credentials.json`） |
| `src/custom-provider-store.ts` | 0600 文件版 `CustomProviderStore`（读写 `custom-providers.json`，校验 `baseUrl`/`model`） |
| `src/providers.ts` | 10 官方 + 2 自定义 Provider 注册表、`normalizeProviderId`、`listProvidersStatus`、`buildModel`、`probeProvider` |
| `src/tools.ts` | BMC 端侧工具集（`run_command`、`read_file`、`write_file`、`read_journal`）与 `toAgentTool` 适配器 |
| `src/server.ts` | 可注入依赖的 HTTP/HTTPS 请求处理器工厂 `createRequestHandler(deps)` 与 `createServer(config, deps)`（便于单元测试无证书启动与 mock 探测/鉴权） |
| `src/index.ts` | 服务进程入口：加载配置、初始化存储、启动监听并处理优雅退出 |
| `tests/providers.test.ts` | 单元测试：`config.ts` 别名兼容、`CustomProviderStore` 读写、`providers.ts` 10+2 注册表与自定义模型构建 |
| `tests/server.test.ts` | HTTP 集成测试：`/healthz`、鉴权（401/Bearer）、`/providers` CRUD（含无 Key 自定义端点、`verify: false`、删除凭证）、已下线旧路由返回 404 |

## 任务清单

### Task 1: 初始化干净仓库骨架与基础元文件

- **涉及文件**：`package.json`、`tsconfig.json`、`build.mjs`、`.gitignore`、`LICENSE`、`config.example.json`
- **Produces**：可安装依赖并执行 `npm run typecheck` / `npm run build` 的仓库骨架（尚未含 `src/`）。
- **步骤**：
  1. 创建目录 `../bmc-llm-agent-oss` 并执行 `git init -b main`。
  2. 写入 `package.json`（`"name": "bmc-llm-agent"`、`"license": "Apache-2.0"`、`"type": "module"`、依赖 `@earendil-works/pi-agent-core@1.4.0` 与 `@earendil-works/pi-ai@1.4.0`、devDependencies `esbuild@^0.25.0`、`typescript@^5.6.0`、`@types/node@^22.0.0`；scripts：`"build": "node build.mjs"`、`"typecheck": "tsc --noEmit"`、`"test": "node build.mjs --test && node --test dist-test/*.test.mjs"`）。
  3. 写入 `tsconfig.json`、`.gitignore`（含 `dist-test/`）、`LICENSE`（Apache-2.0）、`config.example.json`（默认 `port: 3000`、`defaultProvider: "zai-coding-cn"`、`model: "glm-5.3-flash"`）。
  4. 写入 `build.mjs`：默认构建 `src/index.ts` → `dist/agent.mjs`（`bundle: true`, `platform: "node"`, `format: "esm"`, `target: "node22"`），不再生成 `dist/github-copilot.js`；当传入 `--test` 参数时，额外将 `tests/*.test.ts` 编译为 `dist-test/*.test.mjs`（同样 `bundle: true, platform: "node", format: "esm", target: "node22"`）。
  5. 安装依赖（复用本机 npm 缓存或 `npm install`）。
- **验证命令与预期结果**：
  - `cd ../bmc-llm-agent-oss && git status -sb && ls -la` → 处于 `main` 分支，无私有残留文件，`node_modules/@earendil-works/pi-ai` 存在。

### Task 2: 实现三文件配置与持久化存储层

- **涉及文件**：`src/config.ts`、`src/credential-file-store.ts`、`src/custom-provider-store.ts`
- **Consumes**：Task 1 仓库骨架。
- **Produces**：
  - `loadConfig(path?)` 与 `AgentConfig`（含 `normalizeProviderId("zhipu") === "zai-coding-cn"`，静默忽略废弃字段 `copilotModel` 与 `zhipuProtocol`）
  - `FileCredentialStore`、`credentialStorePath()`（写文件前自动 `mkdirSync(dirname(path), { recursive: true })` 并保持 0600 权限）
  - `CustomProviderStore`、`CustomProviderEntry`（`{ baseUrl: string; model: string }`）、`customProviderStorePath()`（写文件前自动 `mkdirSync(dirname(path), { recursive: true })` 并保持 0600 权限）
- **步骤**：
  1. 实现 `src/config.ts`：默认路径 `/var/lib/bmc-agent/config.json`（`BMC_AGENT_CONFIG` 可覆盖）；`defaultProvider` 经别名归一化（`"zhipu"` → `"zai-coding-cn"`），静默忽略废弃的 `copilotModel` 与 `zhipuProtocol`；默认 `model: "glm-5.3-flash"`。
  2. 实现 `src/credential-file-store.ts`：沿用 0600 权限与按 `providerId` 串行化的 `read` / `list` / `modify` / `delete`，`save()` 前调用 `mkdirSync(dirname(this.path), { recursive: true })`。
  3. 实现 `src/custom-provider-store.ts`：0600 权限存储 `custom-providers.json`（`BMC_AGENT_CUSTOM_PROVIDERS` 可覆盖），`save()` 前调用 `mkdirSync(dirname(this.path), { recursive: true })`，提供 `get(id)`、`set(id, entry)`、`delete(id)`、`list()`，校验 `baseUrl` 为合法 `http://` 或 `https://` URL 且 `model` 非空。
- **验证命令与预期结果**：
  - `cd ../bmc-llm-agent-oss && npm run typecheck` → exit 0，无类型错误。

### Task 3: 实现 10+2 Provider 注册表、模型构建与统一连通性探测

- **涉及文件**：`src/providers.ts`
- **Consumes**：Task 2 的 `AgentConfig`、`FileCredentialStore`、`CustomProviderStore`。
- **Produces**：
  - `OFFICIAL_PROVIDERS`（10 项固定清单：`zai-coding-cn`、`deepseek`、`openai`、`anthropic`、`google`、`openrouter`、`kimi-coding`、`moonshotai-cn`、`minimax-cn`、`qwen-token-plan-cn`）
  - `CUSTOM_PROVIDERS`（2 项：`openai-compatible`、`anthropic-compatible`）
  - `normalizeProviderId(id)`、`isKnownProvider(id)`、`isCustomProvider(id)`
  - `buildModel(config, providerId, credentials, customStore, modelOverride?)`：
    - 模型回退契约：官方 Provider 中，当 `providerId === config.defaultProvider` 时优先使用 `modelOverride || config.model`（若 `config.model` 不在目录内则回退 `models.getModels(providerId)[0]?.id`）；其余非默认官方 Provider 使用 `modelOverride || models.getModels(providerId)[0]?.id`；自定义 Provider 始终使用 `modelOverride || customStore.get(providerId).model`（未配置则抛出明确错误）。
  - `listProvidersStatus(config, credentials, customStore)` → 返回数组 `ProviderStatusItem[]`（`id`, `name`, `kind: "official" | "custom"`, `configured`, `authSource`, `models`, `baseUrl?`, `defaultModel?`）；其中自定义 Provider 未配置时 `configured: false, authSource: null, models: []`，已配置时 `configured: true, models: [entry.model], defaultModel: entry.model, baseUrl: entry.baseUrl, authSource: hasCred ? "stored credential" : "none"`。
  - `probeProvider(config, providerId, credentials, customStore, modelOverride?)` → 通过 `pi-ai` `models.completeSimple(model, { messages: [{ role: "user", content: "ping", timestamp: Date.now() }] }, { maxTokens: 4, signal: AbortSignal.timeout(20_000) })` 发起最小探测，显式检查 `if (msg.stopReason === "error") return { ok: false, error: msg.errorMessage || "probe failed", latencyMs }`，捕获异常同样返回 `{ ok: false, error, latencyMs }`。
- **步骤**：
  1. 显式静态导入 10 个官方 provider 工厂（从 `@earendil-works/pi-ai/providers/<id>`），确保 esbuild 静态打包无动态路径缺失。
  2. 为 `openai-compatible`（`openAICompletionsApi()`）与 `anthropic-compatible`（`anthropicMessagesApi()`）用 `createProvider(...)` 动态构建单模型 provider；若 `credentials` 中无 `apiKey`，注入占位 `api_key`（`"no-key"`）支持免认证内网端点。
  3. 实现 `buildModel`（含上述默认/非默认/自定义三路模型回退）、`listProvidersStatus` 与 `probeProvider`（不硬编码厂商 URL，支持注入自定义 `completeFn` 以便单测覆盖 `stopReason === "error"` 分支）。
- **验证命令与预期结果**：
  - `cd ../bmc-llm-agent-oss && npm run typecheck` → exit 0。

### Task 4: 迁移 BMC 工具集并实现可测试的 HTTP/HTTPS 服务与入口

- **涉及文件**：`src/tools.ts`、`src/server.ts`、`src/index.ts`
- **Consumes**：Task 2、Task 3 全部导出符号。
- **Produces**：
  - `bmcTools`、`toAgentTool`（从私有仓迁移并清理私有注释）
  - `createRequestHandler(deps)` 与 `createAgentServer(config, deps)`，支持以下路由与 CORS 契约：
    - CORS：`Access-Control-Allow-Methods: GET,POST,DELETE,OPTIONS`，`Access-Control-Allow-Headers: Authorization,Content-Type`，`OPTIONS` 返回 `204`
    - `GET /healthz`（免鉴权）→ `{ ok: true, provider, model }`
    - 其余路由鉴权：`SESSION` Cookie 调 `verifyBmcSession` 优先，其次 `Bearer <config.token>`；失败返回 `401 { error: "unauthorized" }`
    - `GET /providers` → `{ defaultProvider, defaultModel, providers: ProviderStatusItem[] }`
    - `POST /providers/:id`：
      - 未知 `:id` → `404 { error: "unknown provider" }`；参数缺失或非法 `baseUrl` → `400 { error: ... }`
      - 官方 Provider：接收 `{ apiKey, verify? }`（`apiKey` 必非空）
      - 自定义 Provider：接收 `{ baseUrl, model, apiKey?, verify? }`；`apiKey === undefined` 时保留已有凭证，`apiKey === ""` 时显式清除凭证，非空字符串时写入/更新凭证
      - 保存后按 `verify !== false` 执行 `probeProvider`，返回 `{ ok: true, saved: true, smoke }`
    - `DELETE /providers/:id` → 未知 `:id` 返回 `404`；已知则清除凭证（自定义类同时清除 `custom-providers.json` 中对应条目），返回 `{ ok: true }`
    - `POST /chat` → 保持现有 SSE 协议（`event: text | tool | tool_result | done | error`），按 `{ message, provider, model }` 路由，并发锁返回 `409 { error: "agent busy" }`
    - 旧路由 `/provider/zhipu`、`/provider/status`、`/models`、`/auth/copilot/*` 不再存在，统一返回 `404`
  - `src/index.ts` 进程入口：启动时**不**强制执行 `buildModel`（避免默认 provider 尚未配置时服务崩溃，允许先起服务再通过 WebUI 配置）。
- **步骤**：
  1. 写入 `src/tools.ts`（保持 `run_command`、`read_file`、`write_file`、`read_journal` 工具行为不变）。
  2. 写入 `src/server.ts`，显式设置 `Access-Control-Allow-Methods: GET,POST,DELETE,OPTIONS`，并将 `verifyBmcSession` 与 `probeProvider` 设计为可注入依赖（默认绑定真实实现），便于测试隔离。
  3. 写入 `src/index.ts`：读取配置、初始化两个文件存储、按是否有 `certFile`/`keyFile` 启动 HTTPS 或 HTTP 监听（启动阶段不调用 `buildModel`）。
- **验证命令与预期结果**：
  - `cd ../bmc-llm-agent-oss && npm run typecheck && npm run build` → exit 0；`dist/agent.mjs` 生成且不存在 `dist/github-copilot.js`。

### Task 5: 编写并运行自动化测试（单元测试 + HTTP 接口测试）

- **涉及文件**：`tests/providers.test.ts`、`tests/server.test.ts`、`package.json`（确认 `test` 脚本）
- **Consumes**：Task 2、Task 3、Task 4。
- **Produces**：离线可重复运行的自动化测试套件（不依赖外网、不依赖真实 Key）。
- **步骤**：
  1. 在 `tests/providers.test.ts` 中覆盖：
     - `loadConfig` 将 `"zhipu"` 归一化为 `"zai-coding-cn"` 且忽略 `copilotModel` / `zhipuProtocol`；
     - `CustomProviderStore` 自动创建父目录、读写 0600 权限、非法 URL 拒绝、删除；
     - `OFFICIAL_PROVIDERS` 恰好 10 项（不含 `github-copilot`）、`CUSTOM_PROVIDERS` 恰好 2 项；
     - `buildModel` 为默认 provider（`zai-coding-cn`）、非默认官方 provider（`deepseek` 未传 `modelOverride` 时正确回退到 deepseek 目录首项而非 `glm-5.3-flash`）、无 Key 的 `openai-compatible`、带 Key 的 `anthropic-compatible` 成功构建模型对象；
     - `probeProvider` 注入返回 `{ stopReason: "error", errorMessage: "invalid key" }` 的模拟 `completeFn`，断言返回 `{ ok: false, error: "invalid key" }`（覆盖 `pi-ai` resolve-on-error 语义）。
  2. 在 `tests/server.test.ts` 中启动本地临时 HTTP server（注入 mock `verifyBmcSession` 与 mock `probeProvider`），覆盖：
     - `OPTIONS /providers/deepseek` 返回 `204` 且 `Access-Control-Allow-Methods` 包含 `DELETE`；
     - `GET /healthz` 免鉴权 200；
     - 未鉴权请求 `GET /providers` 返回 401，带合法 Bearer token 返回 200 且含 12 个 provider；
     - `POST /providers/unknown` 返回 404，`POST /providers/deepseek` 缺 `apiKey` 返回 400；
     - `POST /providers/deepseek` 写入 `credentials.json`（验证 0600 权限）并触发探测；
     - `POST /providers/openai-compatible` 允许空 `apiKey`（`verify: false` 跳过探测），`GET /providers` 显示 `configured: true, authSource: "none", models: [entry.model]`；二次编辑 `apiKey: undefined` 保留旧 Key、`apiKey: ""` 清除旧 Key；
     - `DELETE /providers/openai-compatible` 清除后 `configured: false`；
     - 旧路由 `POST /provider/zhipu`、`GET /provider/status`、`GET /models`、`POST /auth/copilot/start` 均返回 404。
  3. 运行 `npm test` 验证全部通过。
- **验证命令与预期结果**：
  - `cd ../bmc-llm-agent-oss && npm test` → exit 0，所有测试 pass，0 fail。

### Task 6: 编写开源文档与敏感面自检

- **涉及文件**：`README.md`
- **Consumes**：Task 1–5 最终实现与接口契约。
- **Produces**：可直接对外开源的 `README.md` 与干净的本地首版 commit。
- **步骤**：
  1. 编写 `README.md`：项目简介、支持的 10+2 Provider 清单、三文件配置说明、HTTP API 参考（`/healthz`、`/providers`、`/chat`）、单文件构建与 OpenBMC 部署方式、**安全边界与风险提示**（`bmcweb` 会话鉴权模型、`run_command` 权限范围、仅限受控管理网/调试环境）。
  2. 在新仓库运行敏感面扫描，确认零凭据、零内网地址、零本机绝对路径残留。
  3. 验证 `dist/agent.mjs` 真实 bundle 可运行性：
     - 缺配置退出：`BMC_AGENT_CONFIG=/nonexistent/config.json node dist/agent.mjs` → 打印 `config not found` 清晰错误而非 `ERR_MODULE_NOT_FOUND`；
     - 临时 HTTP 启动 smoke：用临时目录配置（随机端口 + Bearer token，不写 `certFile`/`keyFile`）后台启动 `node dist/agent.mjs`，请求 `GET /healthz`（200）与 `GET /providers`（带 Bearer，返回 12 个 provider，验证打包后 10+2 provider 与模型目录完整加载），随后终止进程并清理临时目录。
- **验证命令与预期结果**：
  - `cd ../bmc-llm-agent-oss && npm run typecheck && npm run build && npm test` → 全部 exit 0；
  - 敏感面扫描零命中；
  - `dist/agent.mjs` 缺配置退出 + 临时 HTTP 启动 smoke 均通过。

## 执行纪律

- 严格按 Task 1 → Task 6 顺序推进，每个任务跑完对应验证再进入下一个任务。
- 不修改现有私有仓库 `../bmc-llm-agent`。
- 不执行 `git push`。

## 最终验证

1. `cd ../bmc-llm-agent-oss && npm run typecheck` → exit 0
2. `cd ../bmc-llm-agent-oss && npm run build` → exit 0，仅生成 `dist/agent.mjs`（无 `dist/github-copilot.js`）
3. `cd ../bmc-llm-agent-oss && npm test` → exit 0，全部用例通过
4. 仓库根目录敏感面正则扫描 → 0 命中
5. `git status -sb` 与 `git log --oneline` → 干净历史，无 `credentials*.json`、`spikes/`、`deploy.sh` 等未预期文件
