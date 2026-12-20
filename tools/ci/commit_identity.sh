#!/usr/bin/env bash
# 提交署名门禁：这个分支比主干多出来的提交，不许挂 AI 的名字。
# 项目规则（CLAUDE.md / AGENTS.md 4.1）：提交的作者是 Goudu666，不带 AI 的 Co-Authored-By 和会话链接尾巴。
# 三条协作分支还要逐条核对项目署名。外部贡献者保留本人的名字和邮箱。
#   bash tools/ci/commit_identity.sh [主干，默认 origin/main] [分支头，默认 HEAD]
# 查三样：作者 / 提交者的名字和邮箱、提交信息里的 Co-Authored-By、Claude-Session 这类会话尾巴。
# GitHub 网页上点的合并（提交者 GitHub <noreply@github.com>）和 dependabot 的提交不算。
set -euo pipefail
cd "$(dirname "$0")/../.."
base="${1:-origin/main}"
head="${2:-HEAD}"
AI='claude|anthropic|codex|openai|antigravity|copilot|gemini'
# CI 用 PR 的来源分支名，手动检查时默认用当前分支。
branch="${GITHUB_HEAD_REF:-$(git branch --show-current)}"
owner="Goudu666 <18920576017@163.com>"
# 先取到提交再遍历。传错主干或取不到提交要报错，不能算成零条通过。
commits="$(git rev-list "$base..$head")"
bad=0
n=0
while IFS= read -r sha; do
  [[ -n "$sha" ]] || continue
  n=$((n + 1))
  who="$(git show -s --format='%an <%ae>%n%cn <%ce>' "$sha")"
  msg="$(git show -s --format='%B' "$sha")"
  why=""
  case "$branch" in
    ag/*|claude/*|codex/*)
      author="$(git show -s --format='%an <%ae>' "$sha")"
      committer="$(git show -s --format='%cn <%ce>' "$sha")"
      if [[ "$author" != "$owner" ]]; then why="作者须为 $owner"; fi
      if [[ "$committer" != "$owner" && "$committer" != 'GitHub <noreply@github.com>' ]]; then
        why="${why:+$why；}提交者须为 $owner 或 GitHub"
      fi
      ;;
  esac
  if grep -qiE "$AI" <<<"$who"; then why="作者或提交者是 AI：$(tr '\n' ' ' <<<"$who")"; fi
  if grep -qiE "^co-authored-by:.*($AI)" <<<"$msg"; then why="${why:+$why；}提交信息带 AI 的 Co-Authored-By"; fi
  if grep -qiE "^(claude|codex)-session:" <<<"$msg"; then why="${why:+$why；}提交信息带会话链接尾巴"; fi
  if [[ -n "$why" ]]; then
    bad=$((bad + 1))
    echo "✗ $(git show -s --format='%h %s' "$sha" | cut -c1-70)"
    echo "    $why"
  fi
done <<<"$commits"
if [[ $bad -gt 0 ]]; then
  echo "✗ $n 个提交里有 $bad 个署名不对。请先运行 bash tools/ci/agent_identity.sh，复核你自己的分支和提交说明。"
  exit 1
fi
echo "✓ $n 个提交的署名通过检查"
