#!/usr/bin/env bash
# update.sh — 按 .your-skill-collection.json 从维护源 iasiv5/skills 同步 ob-harness 的共享 skills
#
# 与 iasiv5/m（Copilot 插件）解耦：两者是同一维护源（iasiv5/skills，skills/<name> 布局）的
# 独立消费者，各自挑选所需子集，互不绑架演进方向。ob-harness 的取舍记录在本目录的
# .your-skill-collection.json：skills 字段登记要同步的 skill，local 字段登记本地手动
# 维护的 skill（脚本不碰）。
#   - 同步策略：逐 skill 克隆 repo 取 skills/<name>，原子替换本地同名目录，支持
#     ./update.sh <name>... 选择性同步；任一失败即非零退出（防上游结构变化时静默断链）。
#   - 本地存在、但不在 skills ∪ local 中的 skill 目录会被删除并明确打印（manifest 即合同）。
#   - 同步后自动对齐 .dsh/skills 桥接（bestpractice_16）：为每个受管 skill 补齐/修正
#     指向 ../../.claude/skills/<name> 的相对符号链接，并清理目标已消失的断链；
#     斜杠命令 .md 与其他条目一律不动。
#   - update.sh 与 ATTRIBUTIONS.md 自身不参与同步。
#
# 用法:
#   ./update.sh                                  # 同步 manifest 中所有 skills
#   ./update.sh codebase-design                  # 只同步指定的 skill
#
# 环境变量:
#   GITHUB_BASE_URL      GitHub 基址，默认 https://github.com
#   GITHUB_MIRROR        GitHub 镜像基址，默认 https://gh-proxy.com/https://github.com

set -euo pipefail

SKILLS_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd "$SKILLS_DIR/../.." && pwd)"
PYTHON_DIR="$(command -v cygpath >/dev/null 2>&1 && cygpath -w "$SKILLS_DIR" || echo "$SKILLS_DIR")"
TMP_BASE="$(mktemp -d "$SKILLS_DIR/.update_tmp.XXXXXX")"
trap 'rm -rf "$TMP_BASE"' EXIT

command -v python3 >/dev/null 2>&1 || { echo "错误: 需要 python3"; exit 1; }
command -v git >/dev/null 2>&1 || { echo "错误: 需要 git"; exit 1; }

log()  { printf '\033[34m▶\033[0m %s\n' "$*"; }
ok()   { printf '\033[32m✓ 已更新\033[0m\n'; }
done_() { printf '\033[32m✓\033[0m\n'; }
fail() { printf '\033[31m✗ %s\033[0m\n' "$*" >&2; }

FILTER="${*:-}"

# 主源（默认 github.com）与镜像兜底源。镜像源可用环境变量覆盖：
#   GITHUB_MIRROR=https://gh-proxy.com/https://github.com ./update.sh
BASE="${GITHUB_BASE_URL:-https://github.com}"
MIRROR="${GITHUB_MIRROR:-https://gh-proxy.com/https://github.com}"
CLONE_ERR="$TMP_BASE/.clone_err"

clone_url() {  # $1=base $2=repo(owner/name) $3=dest
  git -c http.lowSpeedLimit=1 -c http.lowSpeedTime=60 -c http.connectTimeout=60 \
    clone --depth=1 --quiet "$1/$2.git" "$3" 2>"$CLONE_ERR"
}

is_net_failure() {  # $1=本次耗时(s)
  local err
  err=$(cat "$CLONE_ERR" 2>/dev/null || true)
  (( ${1:-0} >= 50 )) && return 0
  [[ "$err" =~ (timed[[:space:]]out|Connection[[:space:]]timed[[:space:]]out|early[[:space:]]EOF|RPC[[:space:]]failed|Could[[:space:]]not[[:space:]]resolve[[:space:]]host|Connection[[:space:]]refused|Connection[[:space:]]reset|Failed[[:space:]]to[[:space:]]connect|unable[[:space:]]to[[:space:]]access|Empty[[:space:]]reply) ]]
}

get_clone() {
  local repo="$1"
  local dest="$TMP_BASE/${repo//\//__}"

  [[ -d "$dest" ]] && { printf '%s' "$dest"; return 0; }

  if [[ -f "$TMP_BASE/.use_mirror" ]]; then
    if clone_url "$MIRROR" "$repo" "$dest"; then
      printf '%s' "$dest"
      return 0
    fi
    rm -rf "$dest"
    fail "镜像克隆失败: $repo"
    return 1
  fi

  local start=$SECONDS
  if clone_url "$BASE" "$repo" "$dest"; then
    printf '%s' "$dest"
    return 0
  fi
  local dur=$((SECONDS - start))
  rm -rf "$dest"

  if is_net_failure "$dur"; then
    printf '\033[33m    ⚠ github.com 无法触达（60s 内无数据），切换镜像源 %s\033[0m\n' "${MIRROR#https://}" >&2
    : > "$TMP_BASE/.use_mirror"
    if clone_url "$MIRROR" "$repo" "$dest"; then
      printf '%s' "$dest"
      return 0
    fi
    rm -rf "$dest"
    fail "镜像克隆失败: $repo"
    return 1
  fi

  fail "克隆失败: $repo（耗时 ${dur}s）"
  return 1
}

# 输出格式: name TAB repo TAB mode TAB payload
#   mode=subdir: payload=子目录路径（或空）
#   mode=files:  payload=JSON 数组字符串
read_skills() {
  python3 -c "
import json, os, sys
data = json.load(open(os.path.join(sys.argv[2], '.your-skill-collection.json')))
local_skills = set(data.get('local', []))
filters = set(sys.argv[1].split()) if sys.argv[1].strip() else None
for name, cfg in data['skills'].items():
    if name in local_skills:
        continue
    if filters and name not in filters:
        continue
    if 'files' in cfg:
        import json as j
        print(name + '\t' + cfg['repo'] + '\tfiles\t' + j.dumps(cfg['files']))
    else:
        print(name + '\t' + cfg['repo'] + '\tsubdir\t' + cfg.get('subdir', ''))
" "$FILTER" "$PYTHON_DIR"
}

# 输出 manifest 全量受管名单（skills 键 ∪ local），供 stale 判定与 .dsh 桥接。
read_managed_names() {
  python3 -c "
import json, os, sys
data = json.load(open(os.path.join(sys.argv[1], '.your-skill-collection.json')))
for name in sorted(set(data.get('skills', {}).keys()) | set(data.get('local', []))):
    print(name)
" "$PYTHON_DIR"
}

# 列出本地已有的非隐藏一级 skill 目录，每行一个。
list_local_skills() {
  local d
  for d in "$SKILLS_DIR"/*/; do
    [[ -d "$d" ]] || continue
    basename "$d"
  done
}

stage_subdir_contents() {  # $1=src_dir $2=stage_dir
  cp -a "$1/." "$2/"
}

replace_skill_dir() {  # $1=stage_dir $2=dest_dir $3=skill_name
  local stage_dir="$1"
  local dest_dir="$2"
  local skill_name="$3"
  local old_dir="$TMP_BASE/.rollback_${skill_name}"

  rm -rf "$old_dir"
  if [[ -e "$dest_dir" ]]; then
    mv "$dest_dir" "$old_dir"
  fi

  if mv "$stage_dir" "$dest_dir"; then
    rm -rf "$old_dir"
    return 0
  fi

  fail "替换失败: $skill_name"
  rm -rf "$dest_dir"
  if [[ -e "$old_dir" ]]; then
    mv "$old_dir" "$dest_dir"
  fi
  return 1
}

[[ -n "$FILTER" ]] && log "同步 skills: $FILTER" || log "同步 manifest 中所有 skills"
echo

SYNC_OK=0
SYNC_FAIL=0

while IFS=$'\t\r' read -r name repo mode payload; do
  printf '  %s\n' "$name"
  dest="$SKILLS_DIR/$name"
  stage="$TMP_BASE/.stage_${name}"

  rm -rf "$stage"
  mkdir -p "$stage"

  printf '    克隆 https://github.com/%s ... ' "$repo"
  repo_dir=$(get_clone "$repo") || {
    rm -rf "$stage"
    SYNC_FAIL=$((SYNC_FAIL + 1))
    continue
  }

  if [[ "$mode" == "files" ]]; then
    local_err=0
    while IFS=$'\t\r' read -r src_path dest_name; do
      full_src="$repo_dir/$src_path"
      full_dest="$stage/$dest_name"
      mkdir -p "$(dirname "$full_dest")"
      if [[ -f "$full_src" ]]; then
        cp "$full_src" "$full_dest" || { local_err=1; break; }
      elif [[ -d "$full_src" ]]; then
        mkdir -p "$full_dest"
        stage_subdir_contents "$full_src" "$full_dest" || { local_err=1; break; }
      else
        printf '\n'
        fail "路径不存在: $src_path"
        local_err=1
        break
      fi
    done < <(python3 -c "
import json, sys
for item in json.loads(sys.argv[1]):
    print(item['src'] + '\t' + item['dest'])
" "$payload")

    if [[ $local_err -ne 0 ]]; then
      rm -rf "$stage"
      SYNC_FAIL=$((SYNC_FAIL + 1))
      continue
    fi
  elif [[ -n "$payload" ]]; then
    src="$repo_dir/$payload"
    if [[ ! -d "$src" ]]; then
      fail "子目录不存在: $payload"
      rm -rf "$stage"
      SYNC_FAIL=$((SYNC_FAIL + 1))
      continue
    fi
    if ! stage_subdir_contents "$src" "$stage"; then
      fail "复制失败: $name"
      rm -rf "$stage"
      SYNC_FAIL=$((SYNC_FAIL + 1))
      continue
    fi
  else
    if ! stage_subdir_contents "$repo_dir" "$stage"; then
      fail "复制失败: $name"
      rm -rf "$stage"
      SYNC_FAIL=$((SYNC_FAIL + 1))
      continue
    fi
    rm -rf "$stage/.git"
  fi

  if replace_skill_dir "$stage" "$dest" "$name"; then
    ok
    SYNC_OK=$((SYNC_OK + 1))
  else
    rm -rf "$stage"
    SYNC_FAIL=$((SYNC_FAIL + 1))
  fi
done < <(read_skills)

if (( SYNC_FAIL > 0 )); then
  fail "同步完成 ${SYNC_OK} 个、失败 ${SYNC_FAIL} 个——任一失败即非零退出，请检查上方 ✗ 行与 .your-skill-collection.json 的 repo/subdir 口径"
  exit 1
fi

rm -rf "$TMP_BASE"
trap - EXIT

# 受管名单（skills ∪ local）为空 = manifest 损坏或被清空，中止后续删除，防止误删全部本地 skill。
managed_names=()
declare -A managed_set=()
while IFS= read -r name; do
  [[ -n "$name" ]] || continue
  managed_names+=("$name")
  managed_set["$name"]=1
done < <(read_managed_names)

if (( ${#managed_names[@]} == 0 )); then
  fail ".your-skill-collection.json 没有任何受管 skill（skills ∪ local 为空）"
  fail "为防止误删本地 skill，中止清理与桥接。请检查 manifest。"
  exit 1
fi

# ── stale 清理：manifest 即合同（skills ∪ local 之外的本地 skill 目录删除）──
# 必须排在 .dsh 桥接同步之前：被删 skill 的断链此时才已成立。
removed=()
while IFS= read -r name; do
  [[ -n "$name" ]] && [[ -z "${managed_set[$name]:-}" ]] && removed+=("$name")
done < <(list_local_skills)

if (( ${#removed[@]} > 0 )); then
  echo
  log "删除本地多余 skill（不在 manifest skills ∪ local 中，共 ${#removed[@]} 个）"
  for name in "${removed[@]}"; do
    printf '  %s ... ' "$name"
    if rm -rf "${SKILLS_DIR:?}/${name:?}"; then done_; fi
  done
fi

# ── 同步 .dsh/skills 桥接符号链接（bestpractice_16：单一物理来源 + DSH 桥接）──
# DSH 不读 .claude/，靠 .dsh/skills/<name> -> ../../.claude/skills/<name> 相对符号链接桥接。
# 只管理指向 ../../.claude/skills/ 的 skill 链接：为每个受管 skill 补齐/修正，再清理目标
# 已消失的断链；斜杠命令 .md 与外部链接一律不动。
DSH_SKILLS_DIR="$REPO_ROOT/.dsh/skills"
if [[ -d "$DSH_SKILLS_DIR" ]]; then
  echo
  log "同步 .dsh/skills 桥接链接（$DSH_SKILLS_DIR）"
  for name in "${managed_names[@]}"; do
    link="$DSH_SKILLS_DIR/$name"
    dest="../../.claude/skills/$name"
    # 已是正确链接则静默跳过；同名非链接条目（真实目录/文件）不接管，人工确认。
    if [[ -L "$link" ]] && [[ "$(readlink "$link")" == "$dest" ]]; then
      continue
    fi
    if [[ -e "$link" ]] && [[ ! -L "$link" ]]; then
      fail "跳过 $name：.dsh/skills 下存在同名非链接条目，请人工确认"
      continue
    fi
    printf '  %s ... ' "$name"
    if ln -sfn "$dest" "$link"; then done_; fi
  done
  pruned=0
  for link in "$DSH_SKILLS_DIR"/*; do
    [[ -L "$link" ]] || continue
    [[ "$(readlink "$link")" == ../../.claude/skills/* ]] || continue
    if [[ -e "$link" ]]; then continue; fi
    printf '  断链 %s ... ' "$(basename "$link")"
    if rm "$link"; then
      done_
      pruned=$((pruned + 1))
    fi
  done
  if (( pruned == 0 )); then
    printf '  断链清理：无\n'
  fi
else
  log "跳过 .dsh/skills 桥接同步（未找到 $DSH_SKILLS_DIR）"
fi

echo
log "完成！"
echo

if git -C "$SKILLS_DIR" rev-parse --git-dir >/dev/null 2>&1; then
  changed=$(git -C "$SKILLS_DIR" status --short --untracked-files=all -- . || true)
  if [[ -d "$DSH_SKILLS_DIR" ]]; then
    dsh_changed="$(git -C "$DSH_SKILLS_DIR" status --short --untracked-files=all -- . 2>/dev/null || true)"
    if [[ -n "$dsh_changed" ]]; then
      if [[ -n "$changed" ]]; then changed+=$'\n'; fi
      changed+="$dsh_changed"
    fi
  fi
  if [[ -n "$changed" ]]; then
    printf '\033[33m─────────────────────────────────────────\033[0m\n'
    printf '\033[33m  ob-harness 有变更尚未提交：\033[0m\n'
    printf '%s\n' "$changed" | sed 's/^/    /'
    printf '\033[33m─────────────────────────────────────────\033[0m\n'
    printf '  git add -A && git commit -m "sync skills from iasiv5/skills"\n'
  else
    printf '  已是最新，无需提交。\n'
  fi
fi
