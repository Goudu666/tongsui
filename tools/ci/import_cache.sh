#!/usr/bin/env bash
# 导入好的资源（client/.godot/imported）在检查机之间留着用，见 .github/actions/godot-import。
#
# 引擎认旧货只比源文件的指纹：导入设置（.import）改了、导入脚本改了，它都看不出来，会照用旧的。
# 所以这里自己记一份账（client/.godot/imported 旁边的 .import-cache.tsv）：每个文件是照哪份设置、哪份脚本导的；
# 对不上的把引擎的 .md5 删掉，它就会重导那一个。源文件改没改仍旧归引擎查。
#
#   key    打印 base=…（引擎版本和贴图设置，变了就全部重来）和 all=…（所有资源合起来的指纹）
#   check  取回缓存以后、导入以前跑：删掉对不上的，把账换成现在这份
set -euo pipefail
cd "$(dirname "$0")/../.."
note=.import-cache.tsv
store=client/.godot/imported
git=(git -c "safe.directory=*")   # 容器里仓库的主人不是自己

# 导入脚本连着它们 load 的脚本，一路找到底
scripts() {
  local todo=("$@") seen=" " f
  while (( ${#todo[@]} )); do
    f="${todo[0]}"; todo=("${todo[@]:1}")
    [[ "$seen" == *" $f "* || ! -f "client/$f" ]] && continue
    seen+="$f "; echo "client/$f"
    mapfile -t -O "${#todo[@]}" todo < <(grep -oE 'res://[^"]+\.gd' "client/$f" | sed 's|^res://||')
  done
}

# 每行：资源路径 <制表符> 照什么导的
now() {
  local rules
  mapfile -t rules < <(grep -rhoE --include='*.import' '^import_script/path="res://[^"]+' client | sed 's|.*res://||' | sort -u)
  rules="$(scripts "${rules[@]}" | sort | xargs cat | sha256sum | cut -c1-16)"
  "${git[@]}" ls-files client -- '*.import' | sort >"$tmp/files"
  xargs -d '\n' grep -lE '^import_script/path="res://' <"$tmp/files" >"$tmp/scripted" || true
  "${git[@]}" ls-files -s client | awk -F'\t' -v r="$rules" -v s="$tmp/scripted" '
    BEGIN { while ((getline line < s) > 0) own[line] = 1 }
    $2 ~ /\.import$/ { split($1, a, " "); p = $2; sub(/^client\//, "", p); sub(/\.import$/, "", p)
      print p "\t" a[2] (($2 in own) ? "+" r : "") }' | LC_ALL=C sort
}

tmp="$(mktemp -d)"; trap 'rm -rf "$tmp"' EXIT
now >"$tmp/now"
case "${1:-}" in
  key)
    base="$({ grep -hoE 'GODOT_VERSION:-[0-9.]+' tools/ci/build_apk.sh; grep -E '^textures/' client/project.godot; sed -n '/^\[importer_defaults\]/,/^\[/p' client/project.godot; } | sha256sum | cut -c1-12)"
    # 源文件的指纹 git 都有，不用再读一遍
    all="$({ cat "$tmp/now"; "${git[@]}" ls-files -s client | awk -F'\t' '
      { path[NR] = $2; split($1, a, " "); blob[$2] = a[2] }
      END { for (i = 1; i <= NR; i++) if ((path[i] ".import") in blob) print path[i], blob[path[i]] }'; } | sha256sum | cut -c1-20)"
    echo "base=$base"; echo "all=$all"
    ;;
  check)
    if [[ ! -f $note || ! -d $store ]]; then
      echo "没有留下来的，从头导"
      rm -rf "$store"
    else
      LC_ALL=C comm -13 "$tmp/now" "$note" | cut -f1 | while IFS= read -r p; do
        # 导过的文件叫「原名-路径的 md5.后缀」，见引擎的 get_import_base_path
        rm -f "$store/$(basename "$p")-$(printf 'res://%s' "$p" | md5sum | cut -c1-32)".*
        echo "$p"
      done >"$tmp/gone"
      echo "留下来 $(wc -l <"$note") 个，其中 $(wc -l <"$tmp/gone") 个的设置或导入脚本变了，重导"
      head -20 "$tmp/gone"
    fi
    cp "$tmp/now" "$note"
    ;;
  *) echo "用法：$0 key|check" >&2; exit 2 ;;
esac
