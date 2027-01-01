#!/usr/bin/env bash
# 编出 TongsuiRules（native/rules/rules.c：安装包里自带的那台规则机）。
#   bash native/build.sh linux             本机和 CI 里跑测试用的
#   bash native/build.sh android           arm64 和 x86_64（模拟器）两份，要有 NDK（ANDROID_NDK_HOME / ANDROID_NDK / ANDROID_NDK_ROOT）
# 出在 client/native/（不进 git）。有了 client/native/rules.gdextension，Godot 导入工程时就会认它；没有就当没这回事。
# QuickJS 用 quickjs-ng 的发布包（MIT），按版本和校验和取。
set -euo pipefail
cd "$(dirname "$0")/.."
VER=0.11.0
SHA=b456e6aa05522eed9cbf9dec1e947ba1ba6578fd09386391e581339ddabaa641
SRC="${QUICKJS_DIR:-build/quickjs-$VER}"
OUT=client/native
mkdir -p "$OUT" build
if [[ ! -f "$SRC/quickjs.c" ]]; then
  curl -fsSL --retry 5 --retry-delay 3 -o build/quickjs.tar.gz "https://codeload.github.com/quickjs-ng/quickjs/tar.gz/refs/tags/v$VER"
  echo "$SHA  build/quickjs.tar.gz" | sha256sum -c - >/dev/null
  tar xzf build/quickjs.tar.gz -C build
fi
C=("$SRC"/{quickjs,libregexp,libunicode,dtoa}.c)
[[ -f "$SRC/cutils.c" ]] && C+=("$SRC/cutils.c")
FLAGS=(-O2 -DNDEBUG -D_GNU_SOURCE -fPIC -shared -fvisibility=hidden -ffunction-sections -fdata-sections -w -I"$SRC" -Inative/rules)
one() { # 编译器 出到哪儿 其余参数
  local cc="$1" to="$2"; shift 2
  "$cc" "${FLAGS[@]}" "$@" native/rules/rules.c "${C[@]}" -lm -Wl,--gc-sections -Wl,-s -Wl,-z,max-page-size=16384 -o "$to"
  echo "✓ $to（$(($(stat -c %s "$to") / 1024)) KB）"
}
for what in "$@"; do
  case "$what" in
    linux) one "${CC:-cc}" "$OUT/librules.linux.x86_64.so" ;;
    android)
      NDK="${ANDROID_NDK_HOME:-${ANDROID_NDK:-${ANDROID_NDK_ROOT:-}}}"
      [[ -d "$NDK" ]] || { echo "没有安卓 NDK" >&2; exit 1; }
      BIN="$NDK/toolchains/llvm/prebuilt/linux-x86_64/bin"
      one "$BIN/aarch64-linux-android24-clang" "$OUT/librules.android.arm64.so" -static-libgcc
      one "$BIN/x86_64-linux-android24-clang" "$OUT/librules.android.x86_64.so" -static-libgcc
      ;;
    *) echo "不认得：$what" >&2; exit 1 ;;
  esac
done
{
  printf '[configuration]\n\nentry_symbol = "rules_init"\ncompatibility_minimum = "4.7"\nreloadable = false\n\n[libraries]\n\n'
  for p in linux.x86_64 android.arm64 android.x86_64; do
    if [[ -f "$OUT/librules.$p.so" ]]; then printf '%s = "res://native/librules.%s.so"\n' "$p" "$p"; fi
  done
} > "$OUT/rules.gdextension"
