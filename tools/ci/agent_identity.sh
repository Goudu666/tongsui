#!/usr/bin/env bash
# 三个代理共用同一 Git 署名。只作用于本脚本所在仓库，拒绝环境变量覆盖。
set -euo pipefail
cd "$(dirname "$0")/../.."
name=Goudu666
email=180920710+Goudu666@users.noreply.github.com
git config --local user.name "$name"
git config --local user.email "$email"
git config --local user.useConfigOnly true
for ident in GIT_AUTHOR_IDENT GIT_COMMITTER_IDENT; do
    value="$(git var "$ident")"
    if [[ "$value" != "$name <$email> "* ]]; then
        echo "$ident 与项目署名不符，请检查当前 shell 的 Git 环境变量和 worktree 配置。" >&2
        exit 1
    fi
done
printf '✓ %s <%s>\n' "$name" "$email"
