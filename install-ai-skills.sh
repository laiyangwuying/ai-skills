#!/usr/bin/env bash
# =============================================================================
# install-ai-skills.sh
# 一键安装 AI 编码 Skills / Rules（Karpathy、UI/UX、Next.js、NestJS 等）
# 支持 Claude Code、Cursor 和 Codex CLI，支持项目级和全局安装
#
# 用法:
#   bash install-ai-skills.sh [选项]
#
# 选项:
#   --claude        仅安装 Claude Code 规则
#   --cursor        仅安装 Cursor 规则
#   --codex         仅安装 Codex CLI Skills
#   --global        全局安装 (默认: 当前项目)
#   --karpathy      安装 Karpathy Guidelines + Self-Rationalization Guard
#   --uiux          安装 UI/UX Pro Max Skill
#   --nextjs        安装 Vercel React/Next.js Skills
#   --nestjs        安装 NestJS Cursor Rules
#   --react-native  安装 React Native Skills
#   --tdd           安装 TDD / 测试 Skills
#   --awesome       安装 awesome-cursor-skills 精选
#   --cursor-rules  安装 awesome-cursorrules 精选
#   --devops        安装 Docker / CI / DevOps Skills + Rules
#   --perf          安装内核 / 网络 / 性能调优 Skills + Rules
#   --rust          安装 Rust 迁移 Skill（rust-anything）
#   --rust-skills   安装 Rust 开发知识体系（actionbook/rust-skills）
#   --all           安装以上全部
#   --help          显示帮助
#
# 快速一键安装 (curl):
#   项目级:  bash <(curl -fsSL https://raw.githubusercontent.com/laiyangwuying/ai-skills/main/install-ai-skills.sh)
#   全局:    bash <(curl -fsSL https://raw.githubusercontent.com/laiyangwuying/ai-skills/main/install-ai-skills.sh) --global
# =============================================================================

# 不用 `set -e`：各 Skill 包下载失败时只打印 error/warn 并继续，避免单个包
# 网络失败导致整个安装（尤其 --all）中途静默退出。
set -uo pipefail

# ── 颜色 ──────────────────────────────────────────────────────────────────────
RED='\033[0;31m'; GREEN='\033[0;32m'; YELLOW='\033[1;33m'
BLUE='\033[0;34m'; CYAN='\033[0;36m'; BOLD='\033[1m'; RESET='\033[0m'

# ── 源地址 ────────────────────────────────────────────────────────────────────
GITHUB_RAW="https://raw.githubusercontent.com"
KARPATHY_BASE="${GITHUB_RAW}/multica-ai/andrej-karpathy-skills/main"
UIUX_REPO="nextlevelbuilder/ui-ux-pro-max-skill"
UIUX_BASE="${GITHUB_RAW}/${UIUX_REPO}/main"
VERCEL_SKILLS_REPO="vercel-labs/agent-skills"
CALLSTACK_SKILLS_REPO="callstackincubator/agent-skills"
MATTPOCOCK_SKILLS_REPO="mattpocock/skills"
SPENCER_SKILLS_REPO="spencerpauly/awesome-cursor-skills"
CURSORRULES_REPO="PatrickJS/awesome-cursorrules"
KERNEL_CONFIGS_REPO="UtsavBalar1231/claude-code-configs"
PERF_SKILLS_REPO="caomengxuan666/perf-skills"
NGINX_RULES_REPO="sanjeed5/awesome-cursor-rules-mdc"
KADALIAO_SKILLS_REPO="kadaliao/claude-code-skills-collection"
OFFICE_SKILLS_REPO="anthropics/skills"
RUST_ANYTHING_REPO="erkamyaman/rust-anything"
RUST_SKILLS_REPO="actionbook/rust-skills"

# ── 默认配置 ─────────────────────────────────────────────────────────────────
INSTALL_CLAUDE=true
INSTALL_CURSOR=true
INSTALL_CODEX=true
GLOBAL=false
BUNDLES=()
_REPO_TREE_CACHE_DIR=""

# ── 工具函数 ──────────────────────────────────────────────────────────────────
info()    { echo -e "${BLUE}[INFO]${RESET}  $*"; }
success() { echo -e "${GREEN}[✔]${RESET}    $*"; }
warn()    { echo -e "${YELLOW}[WARN]${RESET}  $*"; }
error()   { echo -e "${RED}[✘]${RESET}    $*" >&2; }
header()  { echo -e "\n${BOLD}${CYAN}══ $* ══${RESET}"; }

check_cmd() {
  if ! command -v "$1" &>/dev/null; then
    error "未找到 '$1'，请先安装后重试。"
    exit 1
  fi
}

safe_curl() {
  local url="$1" dest="$2"
  local dir; dir="$(dirname "$dest")"
  mkdir -p "$dir"
  if ! curl -fsSL --connect-timeout 15 --max-time 60 --retry 5 --retry-delay 2 \
    -H "User-Agent: ai-skills-installer/1.0" "$url" -o "$dest" 2>/dev/null; then
    warn "下载失败: $url"
    return 1
  fi
  return 0
}

# GitHub API 请求（带重试与错误提示）
github_api_get() {
  local url="$1"
  local tmp http_code
  tmp="$(mktemp)"
  local -a api_headers=(
    -H "Accept: application/vnd.github+json"
    -H "User-Agent: ai-skills-installer/1.0"
  )
  [[ -n "${GITHUB_TOKEN:-}" ]] && api_headers+=(-H "Authorization: Bearer ${GITHUB_TOKEN}")

  http_code=$(curl -sSL -w "%{http_code}" -o "$tmp" \
    --connect-timeout 20 --max-time 120 \
    --retry 5 --retry-delay 3 --retry-all-errors \
    "${api_headers[@]}" \
    "$url" 2>/dev/null || echo "000")

  if [[ "$http_code" == "200" && -s "$tmp" ]]; then
    cat "$tmp"
    rm -f "$tmp"
    return 0
  fi

  error "GitHub API 失败 (HTTP ${http_code}): ${url}"
  if [[ -s "$tmp" ]]; then
    local hint; hint="$(python3 -c "import json,sys; d=json.load(open('$tmp')); print(d.get('message','')[:120])" 2>/dev/null || head -c 120 "$tmp")"
    [[ -n "$hint" ]] && warn "原因: ${hint}"
  fi
  if [[ "$http_code" == "403" ]]; then
    warn "提示: 可能触发 GitHub API 限流，请稍后重试或设置 GITHUB_TOKEN 环境变量"
  fi
  rm -f "$tmp"
  return 1
}

# 获取仓库文件树（会话内缓存，避免重复请求）
fetch_repo_tree() {
  local repo="$1" branch="${2:-main}"
  local cache_key="${repo//\//_}__${branch}"
  local cache_file="${_REPO_TREE_CACHE_DIR}/${cache_key}"

  if [[ -f "$cache_file" ]]; then
    cat "$cache_file"
    return 0
  fi

  local tree_json
  if ! tree_json=$(github_api_get "https://api.github.com/repos/${repo}/git/trees/${branch}?recursive=1"); then
    return 1
  fi

  printf '%s' "$tree_json" > "$cache_file"
  printf '%s' "$tree_json"
}

# 备用：Contents API 按目录递归（不拉整仓 tree，适合 API 限流）
download_github_path_via_contents() {
  local repo="$1" repo_path="$2" dest_dir="$3" branch="${4:-main}"
  mkdir -p "$dest_dir"

  local count
  count=$(REPO="$repo" PATH_IN_REPO="${repo_path%/}" DEST="$dest_dir" BRANCH="$branch" \
    RAW="$GITHUB_RAW" GITHUB_TOKEN="${GITHUB_TOKEN:-}" python3 <<'PY'
import json, os, subprocess, urllib.request, urllib.error

repo = os.environ["REPO"]
root = os.environ["PATH_IN_REPO"].strip("/")
dest = os.environ["DEST"]
branch = os.environ["BRANCH"]
raw = os.environ["RAW"]
headers = {"User-Agent": "ai-skills-installer/1.0", "Accept": "application/vnd.github+json"}
if os.environ.get("GITHUB_TOKEN"):
    headers["Authorization"] = f"Bearer {os.environ['GITHUB_TOKEN']}"
count = 0

def curl_download(url, out):
    global count
    os.makedirs(os.path.dirname(out) or ".", exist_ok=True)
    r = subprocess.run(
        ["curl", "-fsSL", "--connect-timeout", "15", "--max-time", "60", "--retry", "3", url, "-o", out],
        capture_output=True,
    )
    if r.returncode == 0:
        count += 1
        return True
    return False

def api_list(path):
    url = f"https://api.github.com/repos/{repo}/contents/{path}?ref={branch}"
    req = urllib.request.Request(url, headers=headers)
    with urllib.request.urlopen(req, timeout=30) as resp:
        data = json.load(resp)
    return data if isinstance(data, list) else [data]

def walk(path, rel_base=""):
    try:
        items = api_list(path)
    except Exception:
        return
    for item in items:
        name = item["name"]
        rel = f"{rel_base}/{name}" if rel_base else name
        out = os.path.join(dest, rel)
        if item["type"] == "file":
            url = item.get("download_url") or f"{raw}/{repo}/{branch}/{item['path']}"
            curl_download(url, out)
        elif item["type"] == "dir":
            walk(item["path"], rel)

if root:
    walk(root)
print(count)
PY
) || count=0

  if [[ "${count:-0}" -gt 0 ]]; then
    info "已下载 ${count} 个文件（Contents API）→ ${dest_dir}"
    return 0
  fi
  return 1
}

# 最后备用：至少下载 SKILL.md 等核心文件
download_github_path_minimal() {
  local repo="$1" repo_path="$2" dest_dir="$3" branch="${4:-main}"
  local prefix="${repo_path%/}"
  local ok=0
  for name in SKILL.md AGENTS.md README.md metadata.json; do
    if safe_curl "${GITHUB_RAW}/${repo}/${branch}/${prefix}/${name}" "${dest_dir}/${name}"; then
      (( ok++ )) || true
    fi
  done
  if [[ $ok -gt 0 ]]; then
    warn "仅下载 ${ok} 个核心文件（完整目录下载失败）→ ${dest_dir}"
    return 0
  fi
  return 1
}

# 追加内容并用安装器自写的标记包裹（<!-- ai-skills:MARKER:begin/end -->）。
# 去重只认这个标记，不依赖上游文案是否变化；legacy_marker 用于兼容旧版
# 已追加的裸内容，避免老用户升级后重复追加。
append_if_missing() {
  local file="$1" content="$2" marker="$3" legacy_marker="${4:-}"
  local begin="<!-- ai-skills:${marker}:begin -->"
  local end="<!-- ai-skills:${marker}:end -->"

  if [[ -f "$file" ]]; then
    if grep -qF "$begin" "$file" 2>/dev/null; then
      warn "已存在 '${marker}'，跳过追加到 $file"
      return
    fi
    if [[ -n "$legacy_marker" ]] && grep -qF "$legacy_marker" "$file" 2>/dev/null; then
      warn "已存在旧版 '${marker}' 内容，跳过追加到 $file"
      return
    fi
  fi

  mkdir -p "$(dirname "$file")"
  {
    echo
    echo "$begin"
    printf '%s\n' "$content"
    echo "$end"
  } >> "$file"
}

has_bundle() {
  [[ " ${BUNDLES[*]} " == *" $1 "* ]]
}

GLOBAL_CURSOR_SKILLS="${HOME}/.cursor/skills"
GLOBAL_CLAUDE_SKILLS="${HOME}/.claude/skills"
GLOBAL_CODEX_SKILLS="${HOME}/.agents/skills"

global_cursor_skill_exists() {
  [[ -f "${GLOBAL_CURSOR_SKILLS}/${1}/SKILL.md" ]]
}

global_claude_skill_exists() {
  [[ -f "${GLOBAL_CLAUDE_SKILLS}/${1}/SKILL.md" ]]
}

global_codex_skill_exists() {
  [[ -f "${GLOBAL_CODEX_SKILLS}/${1}/SKILL.md" ]]
}

# 项目级安装前检查：全局已有同名 Skill 则不再写入项目目录（返回 0=可安装, 1=跳过）
can_install_project_skill() {
  local name="$1" target="${2:-all}"

  $GLOBAL && return 0

  if [[ "$target" == "cursor" || "$target" == "all" ]] && $INSTALL_CURSOR; then
    if global_cursor_skill_exists "$name"; then
      warn "跳过 Cursor 项目 Skill: ${name}（全局已有 ${GLOBAL_CURSOR_SKILLS}/${name}/）"
      return 1
    fi
  fi

  if [[ "$target" == "claude" || "$target" == "all" ]] && $INSTALL_CLAUDE; then
    if global_claude_skill_exists "$name"; then
      warn "跳过 Claude 项目 Skill: ${name}（全局已有 ${GLOBAL_CLAUDE_SKILLS}/${name}/）"
      return 1
    fi
  fi

  if [[ "$target" == "codex" || "$target" == "all" ]] && $INSTALL_CODEX; then
    if global_codex_skill_exists "$name"; then
      warn "跳过 Codex 项目 Skill: ${name}（全局已有 ${GLOBAL_CODEX_SKILLS}/${name}/）"
      return 1
    fi
  fi

  return 0
}

# 从 GitHub 仓库递归下载指定目录
download_github_path() {
  local repo="$1" repo_path="$2" dest_dir="$3"
  local branch="${4:-main}"
  local prefix="${repo_path%/}/"
  local tree_json files count=0

  if tree_json=$(fetch_repo_tree "$repo" "$branch"); then
    files=$(echo "$tree_json" | PREFIX="$prefix" python3 -c "
import json, os, sys
data = json.load(sys.stdin)
prefix = os.environ['PREFIX']
for t in data.get('tree', []):
    p = t['path']
    if p.startswith(prefix) and t['type'] == 'blob':
        print(p)
" 2>/dev/null) || files=""

    if [[ -n "$files" ]]; then
      while IFS= read -r item; do
        [[ -z "$item" ]] && continue
        local rel="${item#"${prefix}"}"
        [[ -z "$rel" ]] && continue
        if safe_curl "${GITHUB_RAW}/${repo}/${branch}/${item}" "${dest_dir}/${rel}"; then
          (( count++ )) || true
        fi
      done <<< "$files"
      if [[ $count -gt 0 ]]; then
        info "已下载 ${count} 个文件 → ${dest_dir}"
        return 0
      fi
    fi
  else
    warn "Git Trees API 不可用: ${repo}，尝试 Contents API..."
  fi

  if download_github_path_via_contents "$repo" "$repo_path" "$dest_dir" "$branch"; then
    return 0
  fi

  warn "Contents API 失败，尝试最小化下载..."
  if download_github_path_minimal "$repo" "$repo_path" "$dest_dir" "$branch"; then
    return 0
  fi

  error "无法下载 ${repo}/${repo_path}（Trees / Contents / 最小化均失败）"
  return 1
}

# 安装完整 Skill 目录（Claude + Cursor + Codex）
install_skill_directory() {
  local name="$1" repo="$2" src_path="$3"
  local branch="${4:-main}"
  header "${name} Skill"

  if $INSTALL_CLAUDE && can_install_project_skill "$name" "claude"; then
    local claude_dest="${CLAUDE_SKILLS}/${name}"
    mkdir -p "$claude_dest"
    if download_github_path "$repo" "$src_path" "$claude_dest" "$branch"; then
      success "Claude → ${claude_dest}/"
    fi
  fi

  if $INSTALL_CURSOR && can_install_project_skill "$name" "cursor"; then
    local cursor_dest="${CURSOR_SKILLS_DIR}/${name}"
    mkdir -p "$cursor_dest"
    if download_github_path "$repo" "$src_path" "$cursor_dest" "$branch"; then
      success "Cursor Skill → ${cursor_dest}/"
    fi
  fi

  if $INSTALL_CODEX && can_install_project_skill "$name" "codex"; then
    local codex_dest="${CODEX_SKILLS_DIR}/${name}"
    mkdir -p "$codex_dest"
    if download_github_path "$repo" "$src_path" "$codex_dest" "$branch"; then
      success "Codex Skill → ${codex_dest}/"
    fi
  fi
}

# 从任意仓库安装 Cursor .mdc 规则
install_cursor_rule_from_repo() {
  local repo="$1" src_path="$2"
  local dest_name="${3:-$(basename "$src_path")}"
  local branch="${4:-main}"

  if ! $INSTALL_CURSOR; then return 0; fi
  if $GLOBAL; then
    warn "全局模式跳过 .mdc 规则: ${dest_name}（请在项目级安装或手动添加）"
    return 0
  fi

  local dest="${CURSOR_RULES}/${dest_name}"
  if safe_curl "${GITHUB_RAW}/${repo}/${branch}/${src_path}" "$dest"; then
    success "Cursor Rule → $dest"
  fi
}

# 安装仅含 SKILL.md 的轻量 Skill
install_spencer_skill() {
  local name="$1"
  local src="resources/${name}/SKILL.md"

  if $INSTALL_CLAUDE && can_install_project_skill "$name" "claude"; then
    local dest="${CLAUDE_SKILLS}/${name}/SKILL.md"
    if safe_curl "${GITHUB_RAW}/${SPENCER_SKILLS_REPO}/main/${src}" "$dest"; then
      success "Claude → $dest"
    fi
  fi

  if $INSTALL_CURSOR && can_install_project_skill "$name" "cursor"; then
    local dest="${CURSOR_SKILLS_DIR}/${name}/SKILL.md"
    if safe_curl "${GITHUB_RAW}/${SPENCER_SKILLS_REPO}/main/${src}" "$dest"; then
      success "Cursor → $dest"
    fi
  fi


  if $INSTALL_CODEX && can_install_project_skill "$name" "codex"; then
    local dest="${CODEX_SKILLS_DIR}/${name}/SKILL.md"
    if safe_curl "${GITHUB_RAW}/${SPENCER_SKILLS_REPO}/main/${src}" "$dest"; then
      success "Codex → $dest"
    fi
  fi
}

# 安装 Cursor .mdc 规则（仅项目级有效）
install_cursor_rule() {
  local filename="$1"
  local src="rules/${filename}"

  if ! $INSTALL_CURSOR; then return 0; fi

  if $GLOBAL; then
    warn "全局模式跳过 .mdc 规则: ${filename}（请在项目级安装或手动添加）"
    return 0
  fi

  local dest="${CURSOR_RULES}/${filename}"
  if safe_curl "${GITHUB_RAW}/${CURSORRULES_REPO}/main/${src}" "$dest"; then
    success "Cursor Rule → $dest"
  fi
}

# ── 帮助 ──────────────────────────────────────────────────────────────────────
show_help() {
cat <<EOF
${BOLD}install-ai-skills.sh${RESET} — 一键安装 AI 编码规则

${BOLD}用法:${RESET}
  bash install-ai-skills.sh [选项]

${BOLD}选项:${RESET}
  --claude        仅处理 Claude Code
  --cursor        仅处理 Cursor
  --codex         仅处理 Codex CLI
  --global        全局安装（Claude: ~/.claude/ | Cursor: ~/.cursor/ | Codex: ~/.agents/）
  --karpathy      安装 Karpathy Guidelines + Self-Rationalization Guard
  --uiux          安装 UI/UX Pro Max Skill
  --nextjs        安装 Vercel React/Next.js Skills
  --nestjs        安装 NestJS Cursor Rules（含 anti-hallucination）
  --react-native  安装 React Native / Expo Skills
  --tdd           安装 TDD / 测试 Skills（mattpocock + 精选）
  --awesome       安装 awesome-cursor-skills 精选
  --cursor-rules  安装 awesome-cursorrules 精选 .mdc
  --devops        安装 Docker / CI / Bash / DevOps（Skills + Rules）
  --perf          安装内核 / 网络 / 性能调优（Kernel、perf、NGINX 等）
  --office        安装 Office 文档技能（PPTX / DOCX / XLSX / PDF）
  --rust          安装 Rust 迁移 Skill（rust-anything）
  --rust-skills   安装 Rust 开发知识体系（actionbook/rust-skills，38 个 skill）
  --all           安装以上全部 Skill 包（不含 --office / --rust / --rust-skills）
  --help          显示此帮助

${BOLD}Skill 包来源:${RESET}
  Karpathy        multica-ai/andrej-karpathy-skills
  UI/UX           nextlevelbuilder/ui-ux-pro-max-skill
  Next.js/React   vercel-labs/agent-skills
  NestJS          PatrickJS/awesome-cursorrules
  React Native    callstackincubator/agent-skills
  TDD             mattpocock/skills + spencerpauly/awesome-cursor-skills
  Awesome         spencerpauly/awesome-cursor-skills
  Cursor Rules    PatrickJS/awesome-cursorrules
  DevOps          spencerpauly/awesome-cursor-skills + PatrickJS/awesome-cursorrules
  Perf            UtsavBalar1231/claude-code-configs + caomengxuan666/perf-skills + 等
  Rust            erkamyaman/rust-anything
  Rust Skills     actionbook/rust-skills（router + m 系列 + domain + 工具）

${BOLD}示例:${RESET}
  # 默认：项目级安装 Karpathy + UI/UX
  bash install-ai-skills.sh

  # 全局安装全部
  bash install-ai-skills.sh --all --global

  # NestJS 后端 + TDD（仅 Cursor 项目级）
  bash install-ai-skills.sh --nestjs --tdd --cursor

  # Next.js 前端 Skills
  bash install-ai-skills.sh --nextjs --cursor

  # Codex CLI 全局 Skills
  bash install-ai-skills.sh --all --global --codex

  # 全栈精选 Rules + Skills
  bash install-ai-skills.sh --awesome --cursor-rules

  # Docker + CI / DevOps
  bash install-ai-skills.sh --devops --cursor

  # 内核 / 网络 / 性能调优
  bash install-ai-skills.sh --perf --cursor

${BOLD}curl 一键安装:${RESET}
  bash <(curl -fsSL https://raw.githubusercontent.com/laiyangwuying/ai-skills/main/install-ai-skills.sh)
  bash <(curl -fsSL https://raw.githubusercontent.com/laiyangwuying/ai-skills/main/install-ai-skills.sh) --global
EOF
}

# ── 参数解析 ─────────────────────────────────────────────────────────────────
parse_args() {
  local only_claude=false only_cursor=false only_codex=false

  while [[ $# -gt 0 ]]; do
    case "$1" in
      --claude)       only_claude=true ;;
      --cursor)       only_cursor=true ;;
      --codex)        only_codex=true ;;
      --global)       GLOBAL=true ;;
      --karpathy)     BUNDLES+=("karpathy") ;;
      --uiux)         BUNDLES+=("uiux") ;;
      --nextjs)       BUNDLES+=("nextjs") ;;
      --nestjs)       BUNDLES+=("nestjs") ;;
      --react-native) BUNDLES+=("react-native") ;;
      --tdd)          BUNDLES+=("tdd") ;;
      --awesome)      BUNDLES+=("awesome") ;;
      --cursor-rules) BUNDLES+=("cursor-rules") ;;
      --devops)       BUNDLES+=("devops") ;;
      --perf)         BUNDLES+=("perf") ;;
      --office)       BUNDLES+=("office") ;;
      --rust)         BUNDLES+=("rust") ;;
      --rust-skills)  BUNDLES+=("rust-skills") ;;
      --all)          BUNDLES=(karpathy uiux nextjs nestjs react-native tdd awesome cursor-rules devops perf) ;;
      --help|-h)      show_help; exit 0 ;;
      *) warn "未知参数: $1，已忽略" ;;
    esac
    shift
  done

  # 未指定任何 Skill 包时，默认安装 Karpathy + UI/UX
  if [[ ${#BUNDLES[@]} -eq 0 ]]; then
    BUNDLES=(karpathy uiux)
  fi

  if $only_claude || $only_cursor || $only_codex; then
    INSTALL_CLAUDE=$only_claude
    INSTALL_CURSOR=$only_cursor
    INSTALL_CODEX=$only_codex
  fi
}

# ── 路径计算 ──────────────────────────────────────────────────────────────────
get_paths() {
  if $GLOBAL; then
    CLAUDE_ROOT="$HOME/.claude"
    # Cursor 全局只有 skills 路径（~/.cursor/skills/）
    # 全局 rules 在 Cursor 里是 SQLite，无文件路径，不支持直接写入
    CURSOR_SKILLS_DIR="$HOME/.cursor/skills"
    CURSOR_RULES=""  # 全局模式下不使用
    CODEX_SKILLS_DIR="$HOME/.agents/skills"
  else
    CLAUDE_ROOT="$(pwd)"
    CURSOR_SKILLS_DIR="$(pwd)/.cursor/skills"
    CURSOR_RULES="$(pwd)/.cursor/rules"
    CODEX_SKILLS_DIR="$(pwd)/.agents/skills"
  fi

  CLAUDE_MD="${CLAUDE_ROOT}/CLAUDE.md"
  CLAUDE_SKILLS="${CLAUDE_ROOT}/skills"
}

# ══════════════════════════════════════════════════════════════════════════════
# ── Karpathy Guidelines ──────────────────────────────────────────────────────
# ═════════════════════════════════════════════════════════════════════════════

install_karpathy_claude() {
  header "Karpathy Guidelines → Claude Code"

  local tmpfile; tmpfile="$(mktemp)"
  info "下载 CLAUDE.md ..."
  if ! safe_curl "${KARPATHY_BASE}/CLAUDE.md" "$tmpfile"; then
    error "无法下载 Karpathy CLAUDE.md"; rm -f "$tmpfile"; return 1
  fi

  if [[ -f "$CLAUDE_MD" ]]; then
    warn "已存在 $CLAUDE_MD，将内容追加到末尾"
    # 用安装器标记去重；legacy_marker 兼容旧版追加的裸内容（该字符串存在于上游内容中）
    append_if_missing "$CLAUDE_MD" "$(cat "$tmpfile")" "karpathy-guidelines" \
      "Behavioral guidelines to reduce common LLM coding mistakes"
  else
    mkdir -p "$(dirname "$CLAUDE_MD")"
    cp "$tmpfile" "$CLAUDE_MD"
    success "创建 $CLAUDE_MD"
  fi
  rm -f "$tmpfile"

  # 同时安装 Skill 文件（供 Claude Marketplace）
  if can_install_project_skill "karpathy-guidelines" "claude"; then
    local skill_dest="${CLAUDE_SKILLS}/karpathy-guidelines/SKILL.md"
    info "下载 SKILL.md ..."
    if safe_curl "${KARPATHY_BASE}/skills/karpathy-guidelines/SKILL.md" "$skill_dest"; then
      success "Skill 文件 → $skill_dest"
    fi
  fi
}

install_karpathy_cursor() {
  header "Karpathy Guidelines → Cursor"

  if $GLOBAL; then
    # 全局模式：Cursor 全局 rules 存在 SQLite 里无法直接写入
    # 改为安装到 ~/.cursor/skills/karpathy-guidelines/SKILL.md（全局 skill）
    local skill_dest="${CURSOR_SKILLS_DIR}/karpathy-guidelines"
    info "全局模式：安装为 Cursor Skill (~/.cursor/skills/karpathy-guidelines/)"
    local tmpfile; tmpfile="$(mktemp)"
    local content_src=""
    # 优先用专用 SKILL.md
    if safe_curl "${KARPATHY_BASE}/skills/karpathy-guidelines/SKILL.md" "$tmpfile"; then
      content_src="skill"
    # 回退用 CLAUDE.md 内容
    elif safe_curl "${KARPATHY_BASE}/CLAUDE.md" "$tmpfile"; then
      content_src="claude_md"
    else
      error "无法下载 Karpathy 内容"; rm -f "$tmpfile"; return 1
    fi
    mkdir -p "$skill_dest"
    if [[ "$content_src" == "skill" ]]; then
      cp "$tmpfile" "${skill_dest}/SKILL.md"
    else
      # CLAUDE.md 内容包装成 SKILL.md 格式
      {
        echo "---"
        echo "name: karpathy-guidelines"
        echo "description: Karpathy Guidelines - LLM coding best practices. Use when writing or reviewing code."
        echo "---"
        echo ""
        cat "$tmpfile"
      } > "${skill_dest}/SKILL.md"
    fi
    rm -f "$tmpfile"
    success "Cursor Skill (全局) → ${skill_dest}/SKILL.md"
    info "提示: 重启 Cursor 后在 Settings → Skills 中可见"

  else
    if ! can_install_project_skill "karpathy-guidelines" "cursor"; then
      return 0
    fi
    # 项目级：安装为 .cursor/rules/karpathy-guidelines.mdc
    local rule_dest="${CURSOR_RULES}/karpathy-guidelines.mdc"
    info "下载 Cursor 规则文件 ..."
    if safe_curl "${KARPATHY_BASE}/.cursor/rules/karpathy-guidelines.mdc" "$rule_dest"; then
      success "Cursor 规则 → $rule_dest"
    else
      warn "专用 .mdc 文件不可用，使用 CLAUDE.md 内容回退..."
      local tmpfile; tmpfile="$(mktemp)"
      if safe_curl "${KARPATHY_BASE}/CLAUDE.md" "$tmpfile"; then
        mkdir -p "$(dirname "$rule_dest")"
        {
          echo "---"
          echo "description: Karpathy Guidelines - LLM coding best practices"
          echo "alwaysApply: true"
          echo "---"
          echo ""
          cat "$tmpfile"
        } > "$rule_dest"
        success "Cursor 规则（回退） → $rule_dest"
      fi
      rm -f "$tmpfile"
    fi
  fi
}

install_karpathy_codex() {
  header "Karpathy Guidelines → Codex CLI"

  if ! can_install_project_skill "karpathy-guidelines" "codex"; then
    return 0
  fi

  local skill_dest="${CODEX_SKILLS_DIR}/karpathy-guidelines/SKILL.md"
  info "下载 Codex Skill ..."
  if safe_curl "${KARPATHY_BASE}/skills/karpathy-guidelines/SKILL.md" "$skill_dest"; then
    success "Codex Skill → $skill_dest"
  fi
}

install_self_rationalization_guard() {
  header "Self-Rationalization Guard (kadaliao/claude-code-skills-collection)"
  install_skill_directory "self-rationalization-guard" "$KADALIAO_SKILLS_REPO" "self-rationalization-guard" "master"
}

# ═════════════════════════════════════════════════════════════════════════════
# ── UI/UX Pro Max Skill ───────────────────────────────────────────────────────
# ═════════════════════════════════════════════════════════════════════════════

# uipro-cli 官方安装方式
# 注意: uipro-cli 当前版本不支持 --global 参数
# - 项目级: uipro init --ai cursor → .cursor/rules/ui-ux-pro-max.mdc (rule)
#           uipro init --ai claude → .claude/skills/ui-ux-pro-max/ (skill)
# - 全局: 在临时目录运行 uipro init，再把生成的文件复制到全局路径
install_uiux_via_uipro() {
  local uipro_cmd=""

  # 确保 uipro 可用
  if command -v uipro &>/dev/null; then
    info "uipro-cli 已存在 ($(uipro --version 2>/dev/null || echo 'unknown'))，直接使用"
    uipro_cmd="uipro"
  elif command -v npm &>/dev/null; then
    info "安装 uipro-cli (npm install -g)..."
    local _npm_out
    _npm_out=$(npm install -g uipro-cli 2>&1)
    if command -v uipro &>/dev/null; then
      success "uipro-cli 安装完成"
      uipro_cmd="uipro"
    elif echo "$_npm_out" | grep -qiE "permission|EACCES|EPERM|access denied"; then
      # 权限错误 → 自动重试 sudo
      info "检测到权限错误，尝试 sudo npm install -g uipro-cli ..."
      if sudo npm install -g uipro-cli 2>/dev/null && command -v uipro &>/dev/null; then
        success "uipro-cli 安装完成 (via sudo)"
        uipro_cmd="uipro"
      elif command -v npx &>/dev/null; then
        warn "sudo 安装也失败，改用 npx..."
        uipro_cmd="npx --yes uipro-cli"
      else
        warn "uipro-cli 安装失败"; return 1
      fi
    elif command -v npx &>/dev/null; then
      warn "npm 安装失败，改 npx..."
      uipro_cmd="npx --yes uipro-cli"
    else
      warn "uipro-cli 安装失败 (npm err: $(echo "${_npm_out}" | tail -1))"; return 1
    fi
  else
    warn "未找到 npm/npx，跳过 uipro-cli"; return 1
  fi

  # uipro init 必须在项目目录下运行（不支持 --global）
  # 全局模式：先在临时目录生成文件，再手动移到全局路径
  local tmpdir; tmpdir="$(mktemp -d)"
  local ok=true

  run_uipro_in_dir() {
    local ai="$1" dir="$2"
    pushd "$dir" > /dev/null || return 1
    # 联网，失败再 --offline
    if $uipro_cmd init --ai "$ai" --force 2>/dev/null ||
       $uipro_cmd init --ai "$ai" --force --offline 2>/dev/null; then
      popd > /dev/null || return 1
      return 0
    fi
    popd > /dev/null || return 1
    return 1
  }

  if $GLOBAL; then
    # ── 全局安装：在临时目录生成，再移到全局路径 ──
    if $INSTALL_CLAUDE; then
      if run_uipro_in_dir "claude" "$tmpdir"; then
        # uipro 生成到 $tmpdir/.claude/skills/ui-ux-pro-max/
        local src="${tmpdir}/.claude/skills/ui-ux-pro-max"
        if [[ -d "$src" ]]; then
          mkdir -p "${CLAUDE_SKILLS}"
          rm -rf "${CLAUDE_SKILLS}/ui-ux-pro-max"
          cp -r "$src" "${CLAUDE_SKILLS}/ui-ux-pro-max"
          success "UI/UX Skill → Claude 全局 (${CLAUDE_SKILLS}/ui-ux-pro-max/)"
        else
          warn "uipro 生成目录不存在: $src"; ok=false
        fi
      else
        warn "uipro Claude 安装失败"; ok=false
      fi
    fi

    if $INSTALL_CURSOR; then
      if run_uipro_in_dir "cursor" "$tmpdir"; then
        # uipro cursor 生成到 .cursor/skills/ui-ux-pro-max/ (含 SKILL.md + data/ + scripts/)
        # 全局路径: ~/.cursor/skills/ui-ux-pro-max/
        local src_skill="${tmpdir}/.cursor/skills/ui-ux-pro-max"
        local src_rule="${tmpdir}/.cursor/rules/ui-ux-pro-max.mdc"
        local installed=false

        if [[ -d "$src_skill" && -f "${src_skill}/SKILL.md" ]]; then
          mkdir -p "${CURSOR_SKILLS_DIR}"
          rm -rf "${CURSOR_SKILLS_DIR}/ui-ux-pro-max"
          cp -r "$src_skill" "${CURSOR_SKILLS_DIR}/ui-ux-pro-max"
          success "UI/UX Skill → Cursor 全局 (${CURSOR_SKILLS_DIR}/ui-ux-pro-max/)"
          installed=true
        fi
        # 全局模式下 CURSOR_RULES 为空（全局 rules 无文件路径）跳过 rule 复制
        if [[ -f "$src_rule" && -n "${CURSOR_RULES}" ]]; then
          mkdir -p "${CURSOR_RULES}"
          cp "$src_rule" "${CURSOR_RULES}/ui-ux-pro-max.mdc"
          success "UI/UX Rule  → Cursor (${CURSOR_RULES}/ui-ux-pro-max.mdc)"
          installed=true
        fi
        if ! $installed; then
          # 列出 tmpdir 实际生成了什么，便于调试
          warn "uipro 未生成预期文件，实际内容:"
          find "$tmpdir" -not -path "$tmpdir" | sed "s|$tmpdir/||" | head -20 | while read -r l; do warn "  $l"; done
          ok=false
        fi
      else
        warn "uipro Cursor 安装失败"; ok=false
      fi
    fi

  else
    # ── 项目级安装：直接在当前目录运行 ──
    if $INSTALL_CLAUDE && can_install_project_skill "ui-ux-pro-max" "claude"; then
      if run_uipro_in_dir "claude" "$(pwd)"; then
        success "UI/UX Skill → Claude 项目 (.claude/skills/ui-ux-pro-max/)"
      else
        warn "uipro Claude 安装失败"; ok=false
      fi
    fi

    if $INSTALL_CURSOR && can_install_project_skill "ui-ux-pro-max" "cursor"; then
      if run_uipro_in_dir "cursor" "$(pwd)"; then
        success "UI/UX Skill → Cursor 项目 (.cursor/rules/ui-ux-pro-max.mdc)"
      else
        warn "uipro Cursor 安装失败"; ok=false
      fi
    fi
  fi

  rm -rf "$tmpdir"
  $ok || return 1
  return 0
}


# 手动下载：从 .claude/skills/ 下（仓库里有实际文件）
download_uiux_skill_files() {
  local dest_dir="$1"
  info "手动下载 UI/UX Pro Max 核心文件到 $dest_dir ..."
  mkdir -p "${dest_dir}/data" "${dest_dir}/scripts"

  # SKILL.md 来自仓库 .claude/skills/ui-ux-pro-max/
  local skill_md="${dest_dir}/SKILL.md"
  if ! safe_curl "${UIUX_BASE}/.claude/skills/ui-ux-pro-max/SKILL.md" "$skill_md"; then
    warn "SKILL.md 下载失败，跳过 UI/UX 手动安装"
    return 1
  fi
  success "SKILL.md → $skill_md"

  # 上游文件可能使用 Claude 目录或插件根目录，统一改成实际安装路径。
  # 先替换带 ${CLAUDE_PLUGIN_ROOT} 的完整前缀，避免产生“插件路径 + 绝对路径”。
  sed -i.bak \
    -e "s|\${CLAUDE_PLUGIN_ROOT}/\.claude/skills/ui-ux-pro-max|${dest_dir}|g" \
    -e "s|\.claude/skills/ui-ux-pro-max|${dest_dir}|g" \
    "$skill_md" 2>/dev/null || true
  rm -f "${skill_md}.bak"

  # 直接跟随上游目录，避免数据文件改名或新增 stacks/ 后本地名单过期。
  if ! download_github_path "$UIUX_REPO" "src/ui-ux-pro-max/data" "${dest_dir}/data"; then
    warn "UI/UX data 目录完整下载失败，尝试最小数据集..."
    local data_files=("products.csv" "styles.csv" "colors.csv" "typography.csv" "charts.csv" "landing.csv" "ux-guidelines.csv")
    local f
    for f in "${data_files[@]}"; do
      safe_curl "${UIUX_BASE}/src/ui-ux-pro-max/data/${f}" "${dest_dir}/data/${f}" || warn "  跳过 data/${f}"
    done
  fi

  if ! download_github_path "$UIUX_REPO" "src/ui-ux-pro-max/scripts" "${dest_dir}/scripts"; then
    warn "UI/UX scripts 目录完整下载失败，尝试最小脚本集..."
    local script_files=("search.py" "core.py" "design_system.py")
    local f
    for f in "${script_files[@]}"; do
      safe_curl "${UIUX_BASE}/src/ui-ux-pro-max/scripts/${f}" "${dest_dir}/scripts/${f}" || warn "  跳过 scripts/${f}"
    done
  fi

  info "UI/UX Pro Max 核心目录下载完成"
  return 0
}

install_uiux_claude_manual() {
  header "UI/UX Pro Max Skill → Claude Code (手动下载)"
  can_install_project_skill "ui-ux-pro-max" "claude" || return 0
  local dest="${CLAUDE_SKILLS}/ui-ux-pro-max"
  download_uiux_skill_files "$dest" && success "UI/UX Skill 已安装到 $dest"
}

install_uiux_cursor_manual() {
  header "UI/UX Pro Max Skill → Cursor (手动下载)"

  if $GLOBAL; then
    # 全局模式：下载完整 skill 到 ~/.cursor/skills/ui-ux-pro-max/
    local dest="${CURSOR_SKILLS_DIR}/ui-ux-pro-max"
    if download_uiux_skill_files "$dest"; then
      success "UI/UX Skill 已安装到 $dest"
    fi
  else
    can_install_project_skill "ui-ux-pro-max" "cursor" || return 0
    # 项目级：Cursor 用 .mdc rule 文件（引用 skill 内容）
    # 先安装 skill 文件到 .cursor/skills/，再生成 rule 文件
    local skill_dest="${CURSOR_SKILLS_DIR}/ui-ux-pro-max"
    download_uiux_skill_files "$skill_dest" || true

    # 生成 .cursor/rules/ui-ux-pro-max.mdc
    local rule_file="${CURSOR_RULES}/ui-ux-pro-max.mdc"
    mkdir -p "${CURSOR_RULES}"
    cat > "$rule_file" << 'MDRULE'
---
description: UI/UX Pro Max - Activate for any UI/UX design, build, or review task
alwaysApply: false
---

# UI/UX Pro Max Skill

You are a world-class UI/UX engineer with deep expertise in design systems, color theory, typography, and accessibility. When any UI/UX task is requested, follow this workflow:

## Step 1: Generate Design System

Run the search script to get intelligent recommendations:

```
python3 .cursor/skills/ui-ux-pro-max/scripts/search.py "<product description>" --design-system
```

Or search by domain:
```
python3 .cursor/skills/ui-ux-pro-max/scripts/search.py "<query>" --domain style
python3 .cursor/skills/ui-ux-pro-max/scripts/search.py "<query>" --domain color
python3 .cursor/skills/ui-ux-pro-max/scripts/search.py "<query>" --domain typography
```

## Step 2: Apply Design System to Code

Use the generated design system to write production-ready UI code with:
- Correct color palette and CSS custom properties
- Appropriate font pairings (include Google Fonts import)
- Consistent spacing (4px base grid)
- Stack-specific patterns (Tailwind/React/Vue/etc.)
- WCAG 2.1 AA accessibility compliance

## Pre-Delivery Checklist

- [ ] No emojis as icons (use SVG: Heroicons/Lucide)
- [ ] cursor-pointer on all clickable elements
- [ ] Hover states with smooth transitions (150-300ms)
- [ ] Text contrast minimum 4.5:1
- [ ] Focus states visible for keyboard navigation
- [ ] prefers-reduced-motion respected
- [ ] Responsive: 375px, 768px, 1024px, 1440px
MDRULE
    success "Cursor Rule → $rule_file"
  fi
}

install_uiux_codex_manual() {
  header "UI/UX Pro Max Skill → Codex CLI（手动下载）"
  can_install_project_skill "ui-ux-pro-max" "codex" || return 0
  local dest="${CODEX_SKILLS_DIR}/ui-ux-pro-max"
  if download_uiux_skill_files "$dest"; then
    success "UI/UX Skill 已安装到 $dest"
  fi
}

install_uiux() {
  header "UI/UX Pro Max Skill"

  local uipro_ok=false
  if $INSTALL_CLAUDE || $INSTALL_CURSOR; then
    if install_uiux_via_uipro; then
      uipro_ok=true
    else
      warn "uipro-cli 不可，改用手动 curl 下载..."
    fi
  fi

  # 无论 uipro 是否成功，都验证关键文件是否存在
  # uipro 有时只创建目录而不写入文件（已知 bug），需要补全
  local need_manual_claude=false
  local need_manual_cursor=false
  local need_manual_codex=false

  if $INSTALL_CLAUDE; then
    if ! $GLOBAL && global_claude_skill_exists "ui-ux-pro-max"; then
      : # 使用全局 Skill，无需项目验证
    else
      local claude_skill="${CLAUDE_SKILLS}/ui-ux-pro-max/SKILL.md"
      if [[ ! -f "$claude_skill" ]]; then
        $uipro_ok && warn "uipro 安装后 SKILL.md 不存在，补充手动下载..."
        need_manual_claude=true
      else
        success "Claude SKILL.md 验证通过: $claude_skill"
      fi
    fi
  fi

  if $INSTALL_CURSOR; then
    if ! $GLOBAL && global_cursor_skill_exists "ui-ux-pro-max"; then
      : # 使用全局 Skill，无需项目验证
    else
      local cursor_skill="${CURSOR_SKILLS_DIR}/ui-ux-pro-max/SKILL.md"
      if [[ ! -f "$cursor_skill" ]]; then
        $uipro_ok && warn "uipro 安装后 SKILL.md 不存在，补充手动下载..."
        need_manual_cursor=true
      else
        success "Cursor SKILL.md 验证通过: $cursor_skill"
      fi
    fi
  fi

  if $INSTALL_CODEX; then
    if ! $GLOBAL && global_codex_skill_exists "ui-ux-pro-max"; then
      : # 使用全局 Skill，无需项目验证
    else
      local codex_skill="${CODEX_SKILLS_DIR}/ui-ux-pro-max/SKILL.md"
      if [[ ! -f "$codex_skill" ]]; then
        need_manual_codex=true
      else
        success "Codex SKILL.md 验证通过: $codex_skill"
      fi
    fi
  fi

  if $need_manual_claude; then install_uiux_claude_manual; fi
  if $need_manual_cursor; then install_uiux_cursor_manual; fi
  if $need_manual_codex; then install_uiux_codex_manual; fi
}

# ══════════════════════════════════════════════════════════════════════════════
# ── Vercel React / Next.js Skills ────────────────────────────────────────────
# ══════════════════════════════════════════════════════════════════════════════

install_nextjs_bundle() {
  header "Vercel React / Next.js Skills (vercel-labs/agent-skills)"
  local skills=(
    "react-best-practices"
    "composition-patterns"
    "vercel-optimize"
    "web-design-guidelines"
  )
  for skill in "${skills[@]}"; do
    install_skill_directory "$skill" "$VERCEL_SKILLS_REPO" "skills/${skill}"
  done
}

# ══════════════════════════════════════════════════════════════════════════════
# ── NestJS Cursor Rules ──────────────────────────────────────────────────────
# ══════════════════════════════════════════════════════════════════════════════

install_nestjs_bundle() {
  header "NestJS Cursor Rules (PatrickJS/awesome-cursorrules)"
  local rules=(
    "nestjs-anti-hallucination-cursorrules-prompt-file.mdc"
    "typescript-nestjs-best-practices-cursorrules-promp.mdc"
  )
  for rule in "${rules[@]}"; do
    install_cursor_rule "$rule"
  done
}

# ══════════════════════════════════════════════════════════════════════════════
# ── React Native Skills ──────────────────────────────────────────────────────
# ══════════════════════════════════════════════════════════════════════════════

install_react_native_bundle() {
  header "React Native Skills (callstackincubator/agent-skills)"
  local skills=(
    "react-native-best-practices"
    "upgrading-react-native"
    "react-native-brownfield-migration"
  )
  for skill in "${skills[@]}"; do
    install_skill_directory "$skill" "$CALLSTACK_SKILLS_REPO" "skills/${skill}"
  done

  # Callstack 项目级 Cursor Rules
  if $INSTALL_CURSOR && ! $GLOBAL; then
    header "Callstack React Native Cursor Rules"
    for rule in "react-native-best-practices.mdc" "agent-skills-overview.mdc"; do
      local dest="${CURSOR_RULES}/${rule}"
      if safe_curl "${GITHUB_RAW}/${CALLSTACK_SKILLS_REPO}/main/.cursor/rules/${rule}" "$dest"; then
        success "Cursor Rule → $dest"
      fi
    done
  fi

  # Vercel React Native Skill
  install_skill_directory "react-native-skills" "$VERCEL_SKILLS_REPO" "skills/react-native-skills"
}

# ══════════════════════════════════════════════════════════════════════════════
# ── TDD / Testing Skills ─────────────────────────────────────────────────────
# ══════════════════════════════════════════════════════════════════════════════

install_tdd_bundle() {
  header "TDD / Testing Skills"
  install_skill_directory "tdd" "$MATTPOCOCK_SKILLS_REPO" "skills/engineering/tdd"

  header "TDD 辅助 Skills (awesome-cursor-skills)"
  local skills=(
    "parallel-test-fixing"
    "python-tdd-with-uv"
    "grinding-until-pass"
  )
  for skill in "${skills[@]}"; do
    install_spencer_skill "$skill"
  done
}

# ══════════════════════════════════════════════════════════════════════════════
# ── Docker / CI / DevOps ─────────────────────────────────────────────────────
# ══════════════════════════════════════════════════════════════════════════════

install_devops_bundle() {
  header "Docker / CI / DevOps Skills (spencerpauly/awesome-cursor-skills)"
  local skills=(
    "adding-docker"
    "setting-up-ci"
    "setting-up-terraform"
    "kubernetes-deploying"
    "parallel-ci-triage"
    "incident-response"
  )
  for skill in "${skills[@]}"; do
    install_spencer_skill "$skill"
  done

  header "Docker / CI / DevOps Cursor Rules (PatrickJS/awesome-cursorrules)"
  local rules=(
    "docker.mdc"
    "github-code-quality-cursorrules-prompt-file.mdc"
    "github-cursorrules-prompt-file-instructions.mdc"
    "vercel-deployment.mdc"
    "kubernetes-mkdocs-documentation-cursorrules-prompt.mdc"
  )
  for rule in "${rules[@]}"; do
    install_cursor_rule "$rule"
  done
}

# ══════════════════════════════════════════════════════════════════════════════
# ── Kernel / Network / Performance ───────────────────────────────────────────
# ══════════════════════════════════════════════════════════════════════════════

install_perf_bundle() {
  header "Linux Kernel Pro (UtsavBalar1231/claude-code-configs)"
  install_skill_directory "linux-kernel-pro" "$KERNEL_CONFIGS_REPO" "skills/linux-kernel-pro"

  header "Linux perf Skills (caomengxuan666/perf-skills)"
  install_skill_directory "linux-perf" "$PERF_SKILLS_REPO" ".claude/skills/linux-perf" "master"
  # 附带安装 perf 环境准备脚本
  if $INSTALL_CURSOR && can_install_project_skill "linux-perf" "cursor"; then
    local cursor_perf="${CURSOR_SKILLS_DIR}/linux-perf"
    if safe_curl "${GITHUB_RAW}/${PERF_SKILLS_REPO}/master/setup-perf.sh" "${cursor_perf}/setup-perf.sh"; then
      chmod +x "${cursor_perf}/setup-perf.sh" 2>/dev/null || true
      success "perf 辅助脚本 → ${cursor_perf}/setup-perf.sh"
    fi
  fi
  if $INSTALL_CLAUDE && can_install_project_skill "linux-perf" "claude"; then
    local claude_perf="${CLAUDE_SKILLS}/linux-perf"
    if safe_curl "${GITHUB_RAW}/${PERF_SKILLS_REPO}/master/setup-perf.sh" "${claude_perf}/setup-perf.sh"; then
      chmod +x "${claude_perf}/setup-perf.sh" 2>/dev/null || true
      success "perf 辅助脚本 → ${claude_perf}/setup-perf.sh"
    fi
  fi
  if $INSTALL_CODEX && can_install_project_skill "linux-perf" "codex"; then
    local codex_perf="${CODEX_SKILLS_DIR}/linux-perf"
    if safe_curl "${GITHUB_RAW}/${PERF_SKILLS_REPO}/master/setup-perf.sh" "${codex_perf}/setup-perf.sh"; then
      chmod +x "${codex_perf}/setup-perf.sh" 2>/dev/null || true
      success "perf 辅助脚本 → ${codex_perf}/setup-perf.sh"
    fi
  fi

  header "Performance Skills (spencerpauly/awesome-cursor-skills)"
  local perf_skills=(
    "profiling-performance"
  )
  for skill in "${perf_skills[@]}"; do
    install_spencer_skill "$skill"
  done

  header "Network / Performance Cursor Rules"
  local patrick_rules=(
    "network-troubleshoot.mdc"
    "web-app-optimization-cursorrules-prompt-file.mdc"
    "go-backend-scalability-cursorrules-prompt-file.mdc"
    "docker.mdc"
  )
  for rule in "${patrick_rules[@]}"; do
    install_cursor_rule "$rule"
  done

  install_cursor_rule_from_repo "$NGINX_RULES_REPO" "rules-mdc/nginx.mdc" "nginx-performance.mdc"
}

# ══════════════════════════════════════════════════════════════════════════════
# ── Awesome Cursor Skills 精选 ───────────────────────────────────────────────
# ══════════════════════════════════════════════════════════════════════════════

install_awesome_bundle() {
  header "Awesome Cursor Skills 精选 (spencerpauly/awesome-cursor-skills)"
  local skills=(
    "systematic-debugging"
    "babysitting-pr"
    "codebase-onboarding"
  )
  for skill in "${skills[@]}"; do
    install_spencer_skill "$skill"
  done
}

# ══════════════════════════════════════════════════════════════════════════════
# ── Awesome Cursor Rules 精选 ────────────────────────────────────────────────
# ══════════════════════════════════════════════════════════════════════════════

install_cursor_rules_bundle() {
  header "Awesome Cursor Rules 精选 (PatrickJS/awesome-cursorrules)"
  local rules=(
    "docker.mdc"
    "clean-code.mdc"
    "codequality.mdc"
    "typescript.mdc"
    "nextjs.mdc"
    "react.mdc"
    "nestjs-anti-hallucination-cursorrules-prompt-file.mdc"
    "typescript-nestjs-best-practices-cursorrules-promp.mdc"
    "nextjs-app-router-cursorrules-prompt-file.mdc"
    "nextjs-typescript-cursorrules-prompt-file.mdc"
    "javascript-typescript-code-quality-cursorrules-pro.mdc"
    "react-native-expo-cursorrules-prompt-file.mdc"
    "git-conventional-commit-messages.mdc"
  )
  for rule in "${rules[@]}"; do
    install_cursor_rule "$rule"
  done
}

# ══════════════════════════════════════════════════════════════════════════════
# ── Office Document Skills (PPTX / DOCX / XLSX / PDF) ────────────────────────
# ══════════════════════════════════════════════════════════════════════════════

# 旧版（tfriedel/claude-office-skills）Office Skill 的遗留标记，用于自动迁移。
# 新版 anthropics/skills 结构不同（无 ooxml/，recalc.py 在 scripts/ 下，pdf 无 *_test.py），
# 检测到旧目录时先清空，避免残留文件与新结构混在一起误导模型。
office_skill_is_legacy() {
  local fmt="$1" dir="$2"
  case "$fmt" in
    pptx|docx) [[ -d "$dir/ooxml" ]] ;;
    xlsx)      [[ -f "$dir/recalc.py" ]] ;;
    pdf)       [[ -f "$dir/scripts/check_bounding_boxes_test.py" ]] ;;
    *)         return 1 ;;
  esac
}

# 清理各目标工具目录下遗留的旧版 Office Skill
migrate_office_skill() {
  local fmt="$1" root dir
  local -a roots=()
  $INSTALL_CLAUDE && roots+=("$CLAUDE_SKILLS")
  $INSTALL_CURSOR && roots+=("$CURSOR_SKILLS_DIR")
  $INSTALL_CODEX && roots+=("$CODEX_SKILLS_DIR")
  for root in "${roots[@]}"; do
    dir="${root}/${fmt}"
    if [[ -d "$dir" ]] && office_skill_is_legacy "$fmt" "$dir"; then
      warn "检测到旧版 Office Skill（tfriedel），自动迁移清理: ${dir}/"
      rm -rf "$dir"
    fi
  done
}

install_office_bundle() {
  header "Office Document Skills (anthropics/skills)"

  local formats=(pptx docx xlsx pdf)
  for fmt in "${formats[@]}"; do
    migrate_office_skill "$fmt"
    install_skill_directory "$fmt" "$OFFICE_SKILLS_REPO" "skills/${fmt}"
  done

  warn "Office Skills 依赖 Python / Node.js / pandoc / libreoffice 等，具体以各 skill 的 SKILL.md 为准"
}

# ══════════════════════════════════════════════════════════════════════════════
# ── Rust Migration Skill (rust-anything) ─────────────────────────────────────
# ══════════════════════════════════════════════════════════════════════════════

install_rust_bundle() {
  header "Rust Migration Skill (erkamyaman/rust-anything)"
  install_skill_directory "rust-anything" "$RUST_ANYTHING_REPO" "skills/rust-anything"
  warn "rust-anything 需要 CLI：cargo install rust-anything（使用时需在 PATH 中）"
}

# ══════════════════════════════════════════════════════════════════════════════
# ── Rust Developer Knowledge System (actionbook/rust-skills) ──────────────────
# ══════════════════════════════════════════════════════════════════════════════

install_rust_skills_bundle() {
  header "Rust 开发知识体系 (actionbook/rust-skills)"
  local skills=(
    # 入口与核心
    "rust-router" "rust-learner" "rust-daily" "coding-guidelines" "unsafe-checker"
    # 语言机制 m01-m15
    "m01-ownership" "m02-resource" "m03-mutability" "m04-zero-cost" "m05-type-driven"
    "m06-error-handling" "m07-concurrency" "m09-domain" "m10-performance" "m11-ecosystem"
    "m12-lifecycle" "m13-domain-error" "m14-mental-model" "m15-anti-pattern"
    # 领域知识
    "domain-cli" "domain-web" "domain-cloud-native" "domain-embedded"
    "domain-iot" "domain-ml" "domain-fintech"
    # 工具与实验
    "meta-cognition-parallel" "rust-call-graph" "rust-code-navigator" "rust-deps-visualizer"
    "rust-refactor-helper" "rust-skill-creator" "rust-symbol-analyzer" "rust-trait-explorer"
    # 内部支持（user-invocable: false，供其它 workflow 调用）
    "core-actionbook" "core-agent-browser" "core-dynamic-skills" "core-fix-skill-docs"
  )
  for skill in "${skills[@]}"; do
    install_skill_directory "$skill" "$RUST_SKILLS_REPO" "skills/${skill}"
  done
}

bundle_label() {
  local labels=()
  has_bundle karpathy      && labels+=("Karpathy")
  has_bundle uiux          && labels+=("UI/UX")
  has_bundle nextjs        && labels+=("Next.js")
  has_bundle nestjs        && labels+=("NestJS")
  has_bundle react-native  && labels+=("React Native")
  has_bundle tdd           && labels+=("TDD")
  has_bundle awesome       && labels+=("Awesome")
  has_bundle cursor-rules  && labels+=("Cursor Rules")
  has_bundle devops        && labels+=("DevOps")
  has_bundle perf          && labels+=("Perf")
  has_bundle office        && labels+=("Office")
  has_bundle rust          && labels+=("Rust")
  has_bundle rust-skills   && labels+=("Rust Skills")
  echo "${labels[*]}"
}


# ══════════════════════════════════════════════════════════════════════════════
# ── 汇总报 ──────────────────────────────────────────────────────────────────
# ═════════════════════════════════════════════════════════════════════════════

print_summary() {
  local scope; $GLOBAL && scope="全局" || scope="项目级"
  echo ""
  echo -e "${BOLD}${GREEN}════════════ 安装完成 ════════════${RESET}"
  echo -e "  安装范围: ${CYAN}${scope}${RESET}"
  echo ""

  echo -e "  安装包:   ${CYAN}$(bundle_label)${RESET}"
  echo ""

  if $INSTALL_CLAUDE; then
    echo -e "  ${BOLD}Claude Code:${RESET}"
    has_bundle karpathy     && echo -e "    ✔ Karpathy Guidelines → ${CLAUDE_MD}"
    has_bundle karpathy     && echo -e "    ✔ Karpathy Skill      → ${CLAUDE_SKILLS}/karpathy-guidelines/"
    has_bundle karpathy     && echo -e "    ✔ Self-Rationalization Guard → ${CLAUDE_SKILLS}/self-rationalization-guard/"
    has_bundle uiux         && echo -e "    ✔ UI/UX Pro Max       → ${CLAUDE_SKILLS}/ui-ux-pro-max/"
    has_bundle nextjs       && echo -e "    ✔ Next.js/React       → ${CLAUDE_SKILLS}/{react-best-practices,composition-patterns,...}/"
    has_bundle react-native && echo -e "    ✔ React Native        → ${CLAUDE_SKILLS}/{react-native-best-practices,...}/"
    has_bundle tdd          && echo -e "    ✔ TDD                 → ${CLAUDE_SKILLS}/tdd/"
    has_bundle awesome      && echo -e "    ✔ Awesome Skills      → ${CLAUDE_SKILLS}/{systematic-debugging,babysitting-pr,...}/"
    has_bundle devops       && echo -e "    ✔ DevOps              → ${CLAUDE_SKILLS}/{adding-docker,setting-up-ci,kubernetes-deploying,...}/"
    has_bundle perf         && echo -e "    ✔ Perf                → ${CLAUDE_SKILLS}/{linux-kernel-pro,linux-perf,profiling-performance,...}/"
    has_bundle office       && echo -e "    ✔ Office Skills       → ${CLAUDE_SKILLS}/{pptx,docx,xlsx,pdf}/"
    has_bundle rust         && echo -e "    ✔ Rust Migration      → ${CLAUDE_SKILLS}/rust-anything/"
    has_bundle rust-skills  && echo -e "    ✔ Rust Skills         → ${CLAUDE_SKILLS}/{rust-router,m01-ownership,...}/"
  fi

  if $INSTALL_CURSOR; then
    echo -e "  ${BOLD}Cursor:${RESET}"
    if has_bundle karpathy; then
      if $GLOBAL; then
        echo -e "    ✔ Karpathy Skill (全局) → ${CURSOR_SKILLS_DIR}/karpathy-guidelines/SKILL.md"
      else
        echo -e "    ✔ Karpathy Rule  (项目) → ${CURSOR_RULES}/karpathy-guidelines.mdc"
      fi
    fi
    if has_bundle uiux; then
      if $GLOBAL; then
        echo -e "    ✔ UI/UX Pro Max  (全局) → ${CURSOR_SKILLS_DIR}/ui-ux-pro-max/"
      else
        echo -e "    ✔ UI/UX Pro Max  (项目) → ${CURSOR_SKILLS_DIR}/ui-ux-pro-max/"
        echo -e "    ✔ UI/UX Rule     (项目) → ${CURSOR_RULES}/ui-ux-pro-max.mdc"
      fi
    fi
    has_bundle nextjs       && echo -e "    ✔ Next.js/React Skills → ${CURSOR_SKILLS_DIR}/{react-best-practices,...}/"
    has_bundle nestjs       && echo -e "    ✔ NestJS Rules         → ${CURSOR_RULES}/nestjs-*.mdc"
    has_bundle react-native && echo -e "    ✔ React Native Skills  → ${CURSOR_SKILLS_DIR}/{react-native-best-practices,...}/"
    has_bundle tdd          && echo -e "    ✔ TDD Skills           → ${CURSOR_SKILLS_DIR}/{tdd,parallel-test-fixing,...}/"
    has_bundle awesome      && echo -e "    ✔ Awesome Skills       → ${CURSOR_SKILLS_DIR}/{systematic-debugging,babysitting-pr,...}/"
    has_bundle cursor-rules && echo -e "    ✔ Cursor Rules 精选    → ${CURSOR_RULES}/*.mdc"
    has_bundle devops       && echo -e "    ✔ DevOps Skills        → ${CURSOR_SKILLS_DIR}/{adding-docker,setting-up-ci,...}/"
    has_bundle devops       && echo -e "    ✔ DevOps Rules         → ${CURSOR_RULES}/{docker,github-*,vercel-deployment}.mdc"
    has_bundle perf         && echo -e "    ✔ Perf Skills          → ${CURSOR_SKILLS_DIR}/{linux-kernel-pro,linux-perf,...}/"
    has_bundle perf         && echo -e "    ✔ Perf Rules           → ${CURSOR_RULES}/{network-troubleshoot,nginx-performance}.mdc"
    has_bundle office       && echo -e "    ✔ Office Skills        → ${CURSOR_SKILLS_DIR}/{pptx,docx,xlsx,pdf}/"
    has_bundle rust         && echo -e "    ✔ Rust Migration       → ${CURSOR_SKILLS_DIR}/rust-anything/"
    has_bundle rust-skills  && echo -e "    ✔ Rust Skills          → ${CURSOR_SKILLS_DIR}/{rust-router,m01-ownership,...}/"
    if $GLOBAL; then
      echo -e "  ${YELLOW}注意:${RESET} .mdc 规则仅支持项目级安装；全局 Skills 重启后在 Settings → Skills 可见"
    fi
  fi

  if $INSTALL_CODEX; then
    echo -e "  ${BOLD}Codex CLI:${RESET}"
    has_bundle karpathy     && echo -e "    ✔ Karpathy Skill      → ${CODEX_SKILLS_DIR}/karpathy-guidelines/"
    has_bundle karpathy     && echo -e "    ✔ Self-Rationalization Guard → ${CODEX_SKILLS_DIR}/self-rationalization-guard/"
    has_bundle uiux         && echo -e "    ✔ UI/UX Pro Max       → ${CODEX_SKILLS_DIR}/ui-ux-pro-max/"
    has_bundle nextjs       && echo -e "    ✔ Next.js/React       → ${CODEX_SKILLS_DIR}/{react-best-practices,composition-patterns,...}/"
    has_bundle react-native && echo -e "    ✔ React Native        → ${CODEX_SKILLS_DIR}/{react-native-best-practices,...}/"
    has_bundle tdd          && echo -e "    ✔ TDD                 → ${CODEX_SKILLS_DIR}/{tdd,parallel-test-fixing,...}/"
    has_bundle awesome      && echo -e "    ✔ Awesome Skills      → ${CODEX_SKILLS_DIR}/{systematic-debugging,babysitting-pr,...}/"
    has_bundle devops       && echo -e "    ✔ DevOps              → ${CODEX_SKILLS_DIR}/{adding-docker,setting-up-ci,...}/"
    has_bundle perf         && echo -e "    ✔ Perf                → ${CODEX_SKILLS_DIR}/{linux-kernel-pro,linux-perf,...}/"
    has_bundle office       && echo -e "    ✔ Office Skills       → ${CODEX_SKILLS_DIR}/{pptx,docx,xlsx,pdf}/"
    has_bundle rust         && echo -e "    ✔ Rust Migration      → ${CODEX_SKILLS_DIR}/rust-anything/"
    has_bundle rust-skills  && echo -e "    ✔ Rust Skills         → ${CODEX_SKILLS_DIR}/{rust-router,m01-ownership,...}/"
    if has_bundle nestjs || has_bundle cursor-rules; then
      echo -e "    ${YELLOW}• .mdc 规则仅用于 Cursor，Codex 不安装这些项${RESET}"
    fi
  fi

  echo ""
  echo -e "  ${YELLOW}提示:${RESET}"
  if ! $GLOBAL; then
    echo -e "  • 如新 Skill 未出现，请重启对应的 Claude Code / Cursor / Codex"
    echo -e "  • 如需全局安装，追加 ${CYAN}--global${RESET} 参数重新运行"
  else
    echo -e "  • 全局规则对所有项目生效，重启编辑器后即可使用"
  fi
  echo -e "${BOLD}${GREEN}══════════════════════════════════${RESET}"
}

# ═════════════════════════════════════════════════════════════════════════════
# ── 主流程 ────────────────────────────────────────────────────────────────────
# ═════════════════════════════════════════════════════════════════════════════

main() {
  echo -e "${BOLD}${CYAN}"
  echo "  ╔══════════════════════════════════════════╗"
  echo "  ║     AI Skills & Rules Installer            ║"
  echo "  ╚═══════════════════════════════════════════╝"
  echo -e "${RESET}"

  parse_args "$@"
  check_cmd curl
  check_cmd python3
  _REPO_TREE_CACHE_DIR="$(mktemp -d)"
  trap 'rm -rf "${_REPO_TREE_CACHE_DIR}"' EXIT
  get_paths

  if [[ -n "${GITHUB_TOKEN:-}" ]]; then
    info "已检测到 GITHUB_TOKEN，API 限流上限更高"
  fi

  local scope; $GLOBAL && scope="全局 (Global)" || scope="当前项目 (Project)"
  info "安装范围: ${scope}"
  info "安装目标: $( ($INSTALL_CLAUDE && echo -n 'Claude Code ') ; ($INSTALL_CURSOR && echo -n 'Cursor ') ; ($INSTALL_CODEX && echo -n 'Codex CLI') )"
  info "安装包:   $(bundle_label)"
  echo ""

  if has_bundle karpathy; then
    $INSTALL_CLAUDE && install_karpathy_claude
    $INSTALL_CURSOR && install_karpathy_cursor
    $INSTALL_CODEX && install_karpathy_codex
    install_self_rationalization_guard
  fi

  if has_bundle uiux; then
    install_uiux
  fi

  if has_bundle nextjs;       then install_nextjs_bundle;       fi
  if has_bundle nestjs;       then install_nestjs_bundle;       fi
  if has_bundle react-native; then install_react_native_bundle; fi
  if has_bundle tdd;          then install_tdd_bundle;          fi
  if has_bundle awesome;      then install_awesome_bundle;      fi
  if has_bundle cursor-rules; then install_cursor_rules_bundle; fi
  if has_bundle devops;       then install_devops_bundle;       fi
  if has_bundle perf;         then install_perf_bundle;         fi
  if has_bundle office;       then install_office_bundle;       fi
  if has_bundle rust;         then install_rust_bundle;         fi
  if has_bundle rust-skills;  then install_rust_skills_bundle;  fi

  print_summary
}

main "$@"
