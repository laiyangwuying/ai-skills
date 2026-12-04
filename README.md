# AI Skills Installer

一键安装 AI 编码 **Skills / Rules**，支持 **Claude Code**、**Cursor** 和 **Codex CLI**。可项目级或全局安装，自动去重，避免同名 Skill 重复加载。

**仓库**：[github.com/laiyangwuying/ai-skills](https://github.com/laiyangwuying/ai-skills/tree/main)

---

## 快速开始

### curl 一键装（推荐）

```bash
# 项目级默认：Karpathy + UI/UX
cd /你的项目目录
bash <(curl -fsSL https://raw.githubusercontent.com/laiyangwuying/ai-skills/main/install-ai-skills.sh)

# 全局安装（同时安装到 Claude Code、Cursor 和 Codex CLI）
bash <(curl -fsSL https://raw.githubusercontent.com/laiyangwuying/ai-skills/main/install-ai-skills.sh) --global

# 仅安装 Codex CLI 全局 Skills → ~/.agents/skills/
bash <(curl -fsSL https://raw.githubusercontent.com/laiyangwuying/ai-skills/main/install-ai-skills.sh) --all --global --codex

# 查看全部选项
bash <(curl -fsSL https://raw.githubusercontent.com/laiyangwuying/ai-skills/main/install-ai-skills.sh) --help
```

### 先下载再执行

```bash
curl -fsSL https://raw.githubusercontent.com/laiyangwuying/ai-skills/main/install-ai-skills.sh -o install-ai-skills.sh
bash install-ai-skills.sh [选项]
```

### 本地执行

```bash
cd /你的项目目录
bash /path/to/install-ai-skills.sh --devops --cursor
```

---

## 推荐用法

### 个人开发机（全局 Skills + 项目 Rules）

```bash
# 1. 一次性全局装齐 Skills（约 5–10 分钟）
bash <(curl -fsSL https://raw.githubusercontent.com/laiyangwuying/ai-skills/main/install-ai-skills.sh) --all --global --cursor

# 2. 在具体项目里补装 .mdc 规则（不加 --global）
cd my-backend
bash <(curl -fsSL https://raw.githubusercontent.com/laiyangwuying/ai-skills/main/install-ai-skills.sh) --nestjs --cursor-rules --cursor
```

全局 Skills 供所有项目共用；`.mdc` 规则只能项目级安装（见下文）。

### 团队项目（提交到 git）

```bash
cd /你的项目目录
bash <(curl -fsSL https://raw.githubusercontent.com/laiyangwuying/ai-skills/main/install-ai-skills.sh) --nestjs --nextjs --cursor
git add .cursor/
git commit -m "chore: add AI skills and rules"
```

---

## 命令行选项

### 目标工具

| 选项 | 说明 |
|------|------|
| `--claude` | 仅安装 Claude Code |
| `--cursor` | 仅安装 Cursor |
| `--codex` | 仅安装 Codex CLI |
| `--global` | 全局安装（默认：当前项目目录） |
| `--help` | 显示帮助 |

未指定目标工具时，默认同时安装到 Claude Code、Cursor 和 Codex CLI。目标参数可组合，例如 `--claude --codex`。

### Skill 包（可组合）

| 选项 | 上游仓库 | 说明 |
|------|----------|------|
| `--karpathy` | [multica-ai/andrej-karpathy-skills](https://github.com/multica-ai/andrej-karpathy-skills) + [kadaliao/claude-code-skills-collection](https://github.com/kadaliao/claude-code-skills-collection) | LLM 编码最佳实践 + Self-Rationalization Guard |
| `--uiux` | [nextlevelbuilder/ui-ux-pro-max-skill](https://github.com/nextlevelbuilder/ui-ux-pro-max-skill) | UI/UX 设计系统 |
| `--nextjs` | [vercel-labs/agent-skills](https://github.com/vercel-labs/agent-skills) | React / Next.js 性能与模式 |
| `--nestjs` | [PatrickJS/awesome-cursorrules](https://github.com/PatrickJS/awesome-cursorrules) | NestJS 规则（含 anti-hallucination） |
| `--react-native` | [callstackincubator/agent-skills](https://github.com/callstackincubator/agent-skills) + vercel | React Native / Expo |
| `--tdd` | [mattpocock/skills](https://github.com/mattpocock/skills) + spencerpauly | TDD / 测试 |
| `--awesome` | [spencerpauly/awesome-cursor-skills](https://github.com/spencerpauly/awesome-cursor-skills) | 全栈精选 Skills |
| `--cursor-rules` | [PatrickJS/awesome-cursorrules](https://github.com/PatrickJS/awesome-cursorrules) | 全栈精选 .mdc 规则 |
| `--devops` | spencerpauly + PatrickJS | Docker / CI / DevOps |
| `--perf` | 多仓库精选 | 内核 / 网络 / 性能调优 |
| `--office` | [anthropics/skills](https://github.com/anthropics/skills) | Office 文档技能（PPTX / DOCX / XLSX / PDF） |
| `--rust` | [erkamyaman/rust-anything](https://github.com/erkamyaman/rust-anything) | Rust 迁移（TS/Py/Go/C/… → Rust） |
| `--rust-skills` | [actionbook/rust-skills](https://github.com/actionbook/rust-skills) | Rust 开发知识体系（38 个 skill） |
| `--all` | 以上 **10 个包**全部执行（不含 `--office` / `--rust` / `--rust-skills`） | 内置精选列表，非上游整仓 |

未指定任何包时，默认安装 **Karpathy + UI/UX**。

---

## 各包安装明细

### `--devops`

**Skills**（`spencerpauly/awesome-cursor-skills`）：

`adding-docker` · `setting-up-ci` · `setting-up-terraform` · `kubernetes-deploying` · `parallel-ci-triage` · `incident-response`

**Rules**（`PatrickJS/awesome-cursorrules`，仅项目级）：

`docker.mdc` · `github-code-quality-*.mdc` · `github-cursorrules-prompt-file-instructions.mdc` · `vercel-deployment.mdc` · `kubernetes-mkdocs-documentation-*.mdc`

### `--perf`

**Skills：**

| 来源 | 安装名 | 内容 |
|------|--------|------|
| [UtsavBalar1231/claude-code-configs](https://github.com/UtsavBalar1231/claude-code-configs) | `linux-kernel-pro` | 内核模块、驱动、DMA、调试 |
| [caomengxuan666/perf-skills](https://github.com/caomengxuan666/perf-skills) | `linux-perf` | perf 分析 workflow + `setup-perf.sh` |
| spencerpauly | `profiling-performance` | 性能剖析 |

**Rules**（仅项目级）：

| 来源 | 文件 |
|------|------|
| PatrickJS | `network-troubleshoot.mdc`、`web-app-optimization-*.mdc`、`go-backend-scalability-*.mdc`、`docker.mdc` |
| [sanjeed5/awesome-cursor-rules-mdc](https://github.com/sanjeed5/awesome-cursor-rules-mdc) | `nginx-performance.mdc` |

> 上游暂无独立 RHEL `tuned-adm` / sysctl 专用 .mdc，已用 `web-app-optimization` 等作补充。

### `--rust`

**Skill**（`erkamyaman/rust-anything`）：

`rust-anything` — 把 TypeScript/JavaScript、Python、Go、C、Ruby、Java、Kotlin、PHP、C#、PowerShell、Swift 迁移到 Rust。支持单个热函数到整个应用，逐单元移植并用原程序行为做校验；也可按 spec 新建 Rust CLI 应用。

> 需要 CLI：`cargo install rust-anything`（使用时需在 PATH 中）。

### `--rust-skills`

**Skills**（`actionbook/rust-skills`，38 个）：

| 分组 | Skill |
|------|-------|
| 入口与核心 | `rust-router` · `rust-learner` · `rust-daily` · `coding-guidelines` · `unsafe-checker` |
| 语言机制 | `m01-ownership` · `m02-resource` · `m03-mutability` · `m04-zero-cost` · `m05-type-driven` · `m06-error-handling` · `m07-concurrency` · `m09-domain` · `m10-performance` · `m11-ecosystem` · `m12-lifecycle` · `m13-domain-error` · `m14-mental-model` · `m15-anti-pattern` |
| 领域知识 | `domain-cli` · `domain-web` · `domain-cloud-native` · `domain-embedded` · `domain-iot` · `domain-ml` · `domain-fintech` |
| 工具与实验 | `meta-cognition-parallel` · `rust-call-graph` · `rust-code-navigator` · `rust-deps-visualizer` · `rust-refactor-helper` · `rust-skill-creator` · `rust-symbol-analyzer` · `rust-trait-explorer` |
| 内部支持 | `core-actionbook` · `core-agent-browser` · `core-dynamic-skills` · `core-fix-skill-docs`（`user-invocable: false`，供其它 workflow 调用） |

`rust-router` 会按问题自动路由到对应子 skill（所有权/借用/并发/错误处理/领域等），建议整组装载。

### `--all`

依次执行 10 个包：

```
karpathy → uiux → nextjs → nestjs → react-native → tdd → awesome → cursor-rules → devops → perf
```

注意：

- 只装各包函数内写死的**精选项**，不是上游仓库全量
- Skill 已按包去重，同一 Skill 只在一个包里安装；`.mdc` 规则仍有少量重叠（如 `docker.mdc`），重复安装幂等
- 体积大、耗时长（`nextjs` 单包 200+ 文件），`--uiux` 需 `npm` / `uipro-cli`

---

## 安装路径

| 模式 | Claude Skills | Cursor Skills | Codex Skills | Cursor Rules (.mdc) |
|------|---------------|---------------|--------------|---------------------|
| **项目级**（默认） | `./skills/` | `./.cursor/skills/` | `./.agents/skills/` | `./.cursor/rules/` |
| **全局** `--global` | `~/.claude/skills/` | `~/.cursor/skills/` | `~/.agents/skills/` | ❌ 不支持 |

Codex CLI 按官方约定扫描项目中的 `.agents/skills/`，以及用户全局的 `$HOME/.agents/skills/`。Codex 不使用 Cursor 的 `.mdc` 规则。

### 全局模式与 .mdc 规则

Cursor 的全局 User Rules 存在 **Settings 内部数据库**，没有 `~/.cursor/rules/` 目录。因此 `--global` 时：

- ✅ **Skills** 正常写入 `~/.cursor/skills/`
- ⚠️ **Rules (.mdc)** 跳过并 WARN，需在项目级安装或手动添加到 Settings → Rules

Claude CLI 不使用 `.mdc`；全局用 `~/.claude/CLAUDE.md` + `~/.claude/skills/`。

---

## 防重复安装

### 项目级自动跳过（全局已有同名 Skill）

不加 `--global` 时，若 `~/.cursor/skills/<name>/`、`~/.claude/skills/<name>/` 或 `~/.agents/skills/<name>/` 已存在相应工具的同名 Skill，**不再写入该工具的项目目录**。

```
[WARN]  跳过 Cursor 项目 Skill: adding-docker（全局已有 ~/.cursor/skills/adding-docker/）
```

- 仅针对 **Skills 目录**，`.mdc` 规则不受影响
- 目的：避免 Cursor 重复加载同名 Skill、浪费 Token

### 全局 vs 项目同时存在的影响

若手动在两处都装了同名 Skill，Cursor 可能**两份都加载**，导致上下文重复。建议：

- **个人机**：`--all --global` 一次，项目里不再装同名包
- **团队仓库**：只在项目 `.cursor/skills/` 装，全局不装

---

## curl 示例

```bash
SCRIPT='bash <(curl -fsSL https://raw.githubusercontent.com/laiyangwuying/ai-skills/main/install-ai-skills.sh)'

# 按场景
$SCRIPT --nestjs --cursor                          # NestJS 后端
$SCRIPT --nextjs --cursor                           # Next.js 前端
$SCRIPT --devops --cursor                           # Docker / CI
$SCRIPT --perf --cursor                             # 内核 / 网络 / 性能
$SCRIPT --tdd --cursor                              # TDD / 测试
$SCRIPT --awesome --cursor-rules --cursor           # 全栈精选
$SCRIPT --rust --claude                              # Rust 迁移（rust-anything）
$SCRIPT --rust-skills --claude                       # Rust 开发知识体系（38 个 skill）
$SCRIPT --nestjs --devops --perf --cursor           # 组合
$SCRIPT --nextjs --tdd --codex                      # Codex CLI 项目 Skills

# 全局一次装齐
$SCRIPT --all --global --cursor
$SCRIPT --all --global --codex
```

---

## 前置依赖

| 工具 | 用途 | 必需 |
|------|------|------|
| `curl` | 下载脚本与资源 | ✅ |
| `python3` | 解析 GitHub 文件树 | ✅ |
| `npm` / `npx` | UI/UX Pro Max（`uipro-cli`） | `--uiux` 时需要 |
| `cargo` | rust-anything CLI（`cargo install rust-anything`） | `--rust` 使用时需要 |

### 可选：`GITHUB_TOKEN`

提高 GitHub API 限额，减少 `无法获取文件树` 错误：

```bash
export GITHUB_TOKEN=ghp_xxxx   # Personal Access Token，无需特殊权限
bash <(curl -fsSL ...) --nextjs --cursor
```

脚本对 GitHub 下载有三层降级：**Trees API → Contents API → 最小化下载（SKILL.md）**。

---

## 常见问题

### `--all` 只显示装了 2 个就停了？

旧版在 UI/UX 安装后因 `set -e` 静默退出，后续包未执行。请拉取**最新脚本**后重试。完整 `--all` 需 5–10 分钟，请耐心等待。

### `无法获取 vercel-labs/agent-skills 文件树`？

1. 设置 `GITHUB_TOKEN` 后重试
2. 脚本会自动降级到 Contents API
3. 单独装：`--nextjs --cursor`（比 `--all` 快）

### 项目里和全局都有同名 Skill 会怎样？

可能重复加载、浪费 Token。利用**防重复安装**机制：全局装过后，项目级会自动跳过同名 Skill。

### 想要 .mdc 规则对所有项目生效？

Cursor 无全局 `.mdc` 文件路径。可选方案：

1. 每个项目跑一次（不加 `--global`）装 rules
2. 手动粘贴到 **Settings → Rules → User Rules**

---

## 安装后

1. **重启** Cursor / Claude Code / Codex CLI
2. Cursor 全局 Skills → **Settings → Skills**
3. Codex CLI 中可用 `/skills` 或 `$` 选择 Skill
4. Cursor 项目 Rules → `.cursor/rules/*.mdc`
5. Cursor 项目 Skills → `.cursor/skills/*/SKILL.md`
6. Codex 项目 Skills → `.agents/skills/*/SKILL.md`

---

## License

各 Skill 包遵循其上游仓库许可证。安装脚本可自由使用和修改。
