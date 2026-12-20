#!/usr/bin/env bash
# 提交署名门禁：这个分支比主干多出来的提交，不许挂 AI 的名字。
# 项目规则（CLAUDE.md / AGENTS.md 4.1）：提交的作者是 Goudu666，不带 AI 的 Co-Authored-By 和会话链接尾巴。
# 2026-12-20 把 main 上挂着 Claude 名字的旧提交改写过一遍；谁拿没刷新的旧分支来合，这里会红，旧提交带不回 main。
#   bash tools/ci/commit_identity.sh [主干，默认 origin/main] [分支头，默认 HEAD]
# 查三样：作者 / 提交者的名字和邮箱、提交信息里的 Co-Authored-By、Claude-Session 这类会话尾巴。
# GitHub 网页上点的合并（提交者 GitHub <noreply@github.com>）和 dependabot 的提交不算。
set -euo pipefail
cd "$(dirname "$0")/../.."
base="${1:-origin/main}"
head="${2:-HEAD}"
AI='claude|anthropic|codex|openai|antigravity|copilot|gemini'
bad=0
n=0
while IFS= read -r sha; do
  [[ -n "$sha" ]] || continue
  n=$((n + 1))
  who="$(git show -s --format='%an <%ae>%n%cn <%ce>' "$sha")"
  msg="$(git show -s --format='%B' "$sha")"
  why=""
  if grep -qiE "$AI" <<<"$who"; then why="作者或提交者是 AI：$(tr '\n' ' ' <<<"$who")"; fi
  if grep -qiE "^co-authored-by:.*($AI)" <<<"$msg"; then why="${why:+$why；}提交信息带 AI 的 Co-Authored-By"; fi
  if grep -qiE "^(claude|codex)-session:" <<<"$msg"; then why="${why:+$why；}提交信息带会话链接尾巴"; fi
  if [[ -n "$why" ]]; then
    bad=$((bad + 1))
    echo "✗ $(git show -s --format='%h %s' "$sha" | cut -c1-70)"
    echo "    $why"
  fi
done < <(git rev-list "$base..$head")
if [[ $bad -gt 0 ]]; then
  echo "✗ $n 个提交里有 $bad 个署名不对。自己分支上的：git config user.name Goudu666 && git config user.email 18920576017@163.com，"
  echo "  再 git rebase $base --exec 'git commit --amend --reset-author --no-edit'，尾巴用 git rebase -i 改掉。"
  echo "  如果一下冒出几十个别人的旧提交：这个分支是从改写以前的 main 上开的，从最新 main 重开分支，把自己的提交拣过去。"
  exit 1
fi
echo "✓ $n 个提交的署名都对（没有 AI 的名字、Co-Authored-By、会话尾巴）"
