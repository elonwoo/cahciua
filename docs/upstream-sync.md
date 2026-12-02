# 上游同步与 mod 清单

- 上游：`Menci/Cahciua`，基线 `a059c07`（见 `scripts/upstream-pin.txt`）
- 对比脚本：`scripts/upstream-sync.sh .worktrees/upstream [--diff]`
- 允许清单：`scripts/upstream-allow.txt`
- 上游工作树：`.worktrees/upstream`，detached 在 pin commit，不参与项目文件

## 使用

首次准备：

```bash
git remote add upstream https://github.com/Menci/Cahciua.git
git fetch upstream main
git worktree add --detach .worktrees/upstream upstream/main
```

日常同步：

```bash
git fetch upstream main
git -C .worktrees/upstream checkout --detach upstream/main
scripts/upstream-sync.sh .worktrees/upstream
```

升级 pin 时先改 `scripts/upstream-pin.txt`，再把工作树 checkout 到该 commit；两者不一致时脚本会以 `PIN MISMATCH` 失败。

脚本遍历上游与本地全部文件，再按 allowlist 校验。`MISSING`、`UNREGISTERED MOD`、`UNREGISTERED EXTRA`、`STALE`、`PIN MISMATCH` 任一出现都会以非零退出。`--diff` 在每个 `MOD` 后打印完整差异。

`PIN MISMATCH` 是相对参考实现的收紧：如果工作树检出的 commit 和 `upstream-pin.txt` 不一致，比较基准就已经漂移，脚本直接失败，不把差异归到错误的 pin 上。

## 三态

- `MOD`：两边都有、刻意不同。
- `DEL`：上游有、本地刻意删除。
- `FORK`：本地独有。

与上游逐字节一致的文件不登记。`MOD` 必须确实存在且确实不同，`DEL` 必须在上游存在，`FORK` 必须在本地存在；过期的账本条目按失败处理。

## 本地排除

这些路径属于运行态、构建产物、个人环境或同步工具本身，不参与项目差异面：

- `.git/`、`node_modules/`、`dist/`、`log/`、`coverage/`
- `data/`、`keys/`、`*.db*`、`.env`
- `.worktrees/`、`.claude/`、`.eslintcache`、`.DS_Store`
- 指向 dotfiles 的符号链接：`config.yaml`、`prompts/IDENTITY.md`
- `contacts.json`

`CLAUDE.md -> AGENTS.md` 不排除，按链接目标与上游比较。

## 部署与构建

| 文件 | 处理 | 差异 |
| --- | --- | --- |
| `.dockerignore` | FORK | 构建上下文排除 `node_modules`、本地状态与密钥，体积从约 646 MB 降到约 2 MB。 |
| `bot.Dockerfile` | FORK | 多阶段 slim 镜像：debian-slim + 官方 Node 二进制 + 生产依赖；复制 `.npmrc` 以保持 hoisted 布局。 |
| `runtime.Dockerfile` | FORK | SSH sandbox 镜像：root、仅密钥登录、禁用密码与 keyboard-interactive；固定 `Asia/Shanghai`。 |
| `compose.yaml` | FORK | bot 与 sandbox 跑在私有网络；挂载 config/prompts/data/keys；sandbox home 持久化到 `data/sandbox`。 |
| `scripts/vm.sh` | FORK | driver 的 shell/write/read 通过 SSH 派发到 sandbox；`CAHCIUA_VM`、`CAHCIUA_SSH_KEY` 可覆盖。 |
| `.gitignore` | MOD | 增加 `keys/`（运行时密钥）与 `.worktrees/`（上游工作树）。 |
| `.npmrc` | MOD | `auto-install-peers=false`，避免生产镜像为纯类型 peer 拉入 typescript；`vue` 改为显式依赖。 |
| `eslint.config.ts` | MOD | 忽略 `.worktrees/**`，避免上游工作树被当成本项目源码扫描。 |
| `README.md` | MOD | 增加容器部署与镜像传输流程；删除原生 lottie 依赖要求；启动前先 `pnpm build`。 |
| `package.json` | MOD | `start` 改为 `node dist/index.mjs`；移除 ffmpeg-static、ffprobe-static、lottie-frame；增加 vue。 |
| `pnpm-lock.yaml` | MOD | 上述依赖增删带来的锁定图变化。 |
| `pnpm-workspace.yaml` | MOD | 从 `onlyBuiltDependencies` 移除 ffmpeg-static 与 lottie-frame。 |
| `tsdown.config.ts` | MOD | `unbundle: true` + `root: 'src'`，让 `__dirname` 相对查找在 `dist/` 下继续有效。 |

## 媒体管线：只保留图片 alt text

发布镜像只使用图片 alt text，ffmpeg/ffprobe 动画描述、自定义 emoji 描述、帧提取和后启动回填被整体移除。

| 文件 | 处理 | 差异 |
| --- | --- | --- |
| `config.example.yaml` | MOD | 删除 `animationToText`、`customEmojiToText` 配置。 |
| `src/config/config.ts` | MOD | 删除两组配置的 schema、override 与 resolved 字段。 |
| `src/media/runtime.ts` | MOD | 只构建 image resolver 与缓存 hydrate；删除动画/custom emoji resolver。 |
| `src/adaptation/content.ts` | MOD | 删除 `visitCustomEmoji`。 |
| `src/adaptation/index.ts` | MOD | 停止导出 `visitCustomEmoji`。 |
| `src/adaptation/types.ts` | MOD | 删除 `animationHash` 与 custom emoji 的 alt text/pack/format 字段。 |
| `src/telegram/adaptation.ts` | MOD | 不再映射上述字段。 |
| `src/telegram/bot.ts` | MOD | 删除 `getCustomEmojiInfo` 及其 MTProto 下载逻辑。 |
| `src/telegram/manager.ts` | MOD | 删除帧提取、动画描述与 custom emoji 阻塞转换。 |
| `src/telegram/message/resolve-metadata.ts` | MOD | 删除 custom emoji 包名/格式解析。 |
| `src/telegram/message/teleproto.ts` | MOD | 删除 custom emoji/sticker 的 `emoji`、`customEmojiId` 字段。 |
| `src/telegram/message/types.ts` | MOD | 删除 custom emoji 解析结果与 `animationHash` 字段。 |
| `src/telegram/index.ts` | MOD | 删除 post-startup 导出。 |
| `src/startup/index.ts` | MOD | 不再执行 post-startup 回填。 |
| `src/container/registrars/driver.ts` | MOD | 删除 post-startup 注册（同时含时区改动）。 |
| `src/container/registrars/media.ts` | MOD | 删除 custom emoji resolver 依赖。 |
| `src/container/registrars/telegram.ts` | MOD | 删除 animation/custom emoji resolver 选项。 |
| `src/container/tokens.ts` | MOD | 删除 post-startup token。 |
| `src/db/index.ts` | MOD | 删除 `updateEventAttachments` 导出。 |
| `src/db/persistence.ts` | MOD | 删除 `updateEventAttachments`。 |
| `src/rendering/index.ts` | MOD | alt text 只渲染 `<image>`；不再有 `<sticker>`/`<animation>`/`<custom-emoji>`（同时含时区改动）。 |
| `prompts/system.velin.md` | MOD | 删除 custom emoji 与 sticker alt text 示例。 |
| `docs/dcp-design.md` | MOD | 删除 post-startup 与动画/custom emoji 描述。 |
| `docs/telegram-module-architecture.md` | MOD | 删除 post-startup 模块与动画转换描述。 |

## 测试文件

| 文件 | 处理 | 差异 |
| --- | --- | --- |
| `src/driver/compaction-controller.test.ts` | MOD | fixture 删除 `animationToText`/`customEmojiToText`。 |
| `src/driver/driver-characterization.test.ts` | MOD | 同上。 |
| `src/driver/probe-vs-primary.test.ts` | MOD | 同上。 |
| `src/driver/system-prompt.test.ts` | MOD | 删除已移除的动画 prompt 模板与 XML 标签断言。 |
| `src/telegram/manager.test.ts` | MOD | 删除已移除的 resolver 选项。 |
| `src/telegram/message/resolve-metadata.test.ts` | MOD | 适配 custom emoji 解析的删除。 |

## 时区

时区是产品常量，不是配置项。两个镜像通过 `TZ` 与 `/etc/localtime` 固定到 `Asia/Shanghai`，偏移一律取进程时区。

| 文件 | 处理 | 差异 |
| --- | --- | --- |
| `src/time.ts` | FORK | 新的共享模块：`captureUtcOffset()` 与 `formatTimestamp()`。 |
| `src/driver/wakeup.ts` | MOD | `localTimeNow()` 改用共享的 `formatTimestamp`，删除重复格式化。 |
| `src/rendering/index.ts` | MOD | 从 `src/time.ts` 导入 `formatTimestamp`。 |
| `src/background-task/manager.ts` | MOD | 使用共享 `captureUtcOffset()`。 |
| `src/telegram/ingress-meta.ts` | MOD | 使用共享 `captureUtcOffset()`。 |
| `src/telegram/driver-hooks.ts` | MOD | 使用共享 `captureUtcOffset()`。 |
| `src/container/registrars/driver.ts` | MOD | 使用共享 `captureUtcOffset()`（同时含媒体管线改动）。 |
| `drizzle/0034_fix_utc_offset.sql` | FORK | 把存量 `utc_offset_min = 0` 回填为 480。 |
| `drizzle/meta/0034_snapshot.json` | FORK | 0034 的 schema 快照。 |
| `drizzle/meta/_journal.json` | MOD | 登记 0034。 |
| `AGENTS.md` | MOD | 记录固定时区不变量、部署命令与图片-only 媒体管线。 |

## 提示词与项目指南

| 文件 | 处理 | 差异 |
| --- | --- | --- |
| `prompts/style-enforcements.md` | MOD | 删除整段 prohibited-topic 限制与致谢/确认类消息的强制沉默清单。 |
| `AGENTS.md` | MOD | 与上游的差异集中在媒体管线、部署与启动顺序、时区不变量。 |

## 上游删除

| 上游路径 | 删除原因 |
| --- | --- |
| `docs/content-aware-frame-selection.md` | 帧提取已移除，设计文档随之删除。 |
| `patches/lottie-frame.patch` | 不再使用原生 lottie-frame。 |
| `prompts/animation-to-text-system.velin.md` | 动画描述管线已移除。 |
| `prompts/custom-emoji-to-text-system.velin.md` | 自定义 emoji 描述管线已移除。 |
| `prompts/sticker-animation-to-text-system.velin.md` | 贴纸动画描述管线已移除。 |
| `scripts/test-animation-to-text.ts` | 动画描述管线已移除。 |
| `src/media/animation-to-text-prompt.ts` | 动画描述管线已移除。 |
| `src/media/animation-to-text.ts` | 动画描述管线已移除。 |
| `src/media/custom-emoji-to-text-prompt.ts` | 自定义 emoji 描述管线已移除。 |
| `src/media/custom-emoji-to-text.ts` | 自定义 emoji 描述管线已移除。 |
| `src/media/frame-extractor.test.ts` | 帧提取已移除。 |
| `src/media/frame-extractor.ts` | 帧提取已移除。 |
| `src/telegram/post-startup.ts` | 历史媒体回填已移除。 |
| `src/types/ffprobe-static.d.ts` | ffprobe-static 依赖已移除。 |
| `src/types/lottie-frame.d.ts` | lottie-frame 依赖已移除。 |

## 上游原样

脚本退出码为 0 就表示：除上述 `MOD` / `DEL` / `FORK` 条目外，所有文件与 `a059c07` 逐字节一致。`src/projection/`、`src/unified-api/`、`src/llm/`（`call.ts` 已还原）、`src/db/schema.ts`、`drizzle/` 的 0000-0033 迁移等都不在差异面内。

## 无上游对应（fork 模块）

- 部署：`.dockerignore`、`bot.Dockerfile`、`runtime.Dockerfile`、`compose.yaml`、`scripts/vm.sh`
- 时区：`src/time.ts`、`drizzle/0034_fix_utc_offset.sql`、`drizzle/meta/0034_snapshot.json`
- 同步工具：`scripts/upstream-sync.sh`、`scripts/upstream-allow.txt`、`scripts/upstream-pin.txt`、`docs/upstream-sync.md`

## 目录边界

部署代码全部在 `src/` 之外（Dockerfile、compose、`scripts/vm.sh`），核心代码不 import 它们；`scripts/vm.sh` 通过配置里的命令数组调用，不是 TypeScript 依赖。因此当前不需要 `no-restricted-imports` 边界规则。如果以后引入 `src/deploy/`，再按方法论增加 ESLint 规则并做一次反向注入验证。

## 同步流程

1. `git fetch upstream main`，把 `.worktrees/upstream` checkout 到目标 commit，更新 `scripts/upstream-pin.txt`。
2. 运行 `scripts/upstream-sync.sh .worktrees/upstream`，逐条处理 `MISSING` / `UNREGISTERED` / `STALE` / `PIN MISMATCH`。
3. 对每个 `MOD`：整文件取上游版本，再按平台 mod 与部署 mod 两张表重放，不手工挑片段。
4. 上游新增文件整块跟进；上游删除文件同步删除并补 `DEL` 原因。
5. 跑 `pnpm typecheck` / `pnpm lint` / `pnpm test:run` / `pnpm build`。
6. 更新 pin、allowlist、本文档，和代码放在同一个提交里。


