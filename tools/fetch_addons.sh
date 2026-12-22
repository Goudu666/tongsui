#!/usr/bin/env bash
# 拉取客户端依赖：寒蝉全圆体（界面字）+ 霞鹜文楷（缺字时的退路）（可选，美术用）；--update-nakama 升级随仓库提交的 nakama-godot 插件
# 界面三套字（docs/UI.md「字」）：得意黑（大字）、思源黑体（正文半粗、剪字最粗，从一份可变字体里切两档，见 tools/subset_font.py）
# 用法：bash tools/fetch_addons.sh [--no-font] [--update-nakama]
set -euo pipefail
cd "$(dirname "$0")/../client"

NAKAMA_GODOT_TAG="v3.4.0"
WENKAI_TAG="v1.522"
# 寒蝉全圆体 v3.000（OFL 1.1，github.com/Warren2060/ChillRound）：取 npm 上原样打包的那份（只有一个 ttf），校验和钉死
CHILL_ROUND_TGZ="https://registry.npmjs.org/@fontpkg/chill-round-f/-/chill-round-f-3.0.0.tgz"
CHILL_ROUND_SHA256="a8f0d23626e9aad41916b91153e0e7319959ee9b5b55dfcb0a16cf0bd3a32bce"
# 得意黑 v2.0.1（OFL 1.1，github.com/atelier-anchor/smiley-sans）
SMILEY_ZIP="https://github.com/atelier-anchor/smiley-sans/releases/download/v2.0.1/smiley-sans-v2.0.1.zip"
SMILEY_SHA256="299c0be6c960ae37361762eca76f7d0cd516615435bb96c0d4b98a1e70178a07"
# 思源黑体简体（Noto Sans SC，OFL 1.1）可变字体和 Anton（大号数字，OFL 1.1）：google/fonts 上钉死一个提交
GF="https://raw.githubusercontent.com/google/fonts/ba5b6e57f9ba58c967fbe54dafb5eaa12fcc77c9/ofl"
NOTO_SHA256="a3041811a78c361b1de50f953c805e0244951c21c5bd412f7232ef0d899af0da"
ANTON_SHA256="a4ba3a92350ebb031da0cb47630ac49eb265082ca1bc0450442f4a83ab947cab"

# nakama-godot 插件已经随仓库提交（client/addons/com.heroiclabs.nakama，Apache-2.0，去掉了用不到的 Satori），
# CI 导出的 APK 直接带着它，两台手机装上就能联机。只有升级插件版本时才需要：bash tools/fetch_addons.sh --update-nakama
if [[ " $* " == *" --update-nakama "* ]]; then
  echo "→ nakama-godot ${NAKAMA_GODOT_TAG}"
  tmp="$(mktemp -d)"
  git clone -q --depth 1 --branch "$NAKAMA_GODOT_TAG" https://github.com/heroiclabs/nakama-godot "$tmp/ng"
  rm -rf addons/com.heroiclabs.nakama
  cp -r "$tmp/ng/addons/com.heroiclabs.nakama" addons/
  cp "$tmp/ng/LICENSE" addons/com.heroiclabs.nakama/LICENSE
  rm -rf addons/com.heroiclabs.nakama/Satori addons/com.heroiclabs.nakama/Satori.gd* addons/com.heroiclabs.nakama/dotnet-utils "$tmp"
fi

if [[ " $* " != *" --no-font "* ]]; then
  echo "→ 霞鹜文楷 ${WENKAI_TAG}（约 25 MB，正式打包前建议用 pyftsubset 裁成常用字）"
  mkdir -p fonts
  curl -fL --progress-bar -o fonts/LXGWWenKai-Regular.ttf \
    "https://github.com/lxgw/LxgwWenKai/releases/download/${WENKAI_TAG}/LXGWWenKai-Regular.ttf"
  echo "→ 寒蝉全圆体 3.000（约 6 MB，界面字）"
  tmp="$(mktemp -d)"
  curl -fL --progress-bar -o "$tmp/chill.tgz" "$CHILL_ROUND_TGZ"
  echo "${CHILL_ROUND_SHA256}  $tmp/chill.tgz" | sha256sum -c --quiet -
  tar -xzf "$tmp/chill.tgz" -C "$tmp" package/ChillRoundF.ttf
  mv "$tmp/package/ChillRoundF.ttf" fonts/ChillRoundF.ttf
  echo "→ 得意黑 2.0.1、思源黑体、Anton（约 24 MB，裁完 7 MB 左右）"
  curl -fL --progress-bar -o "$tmp/smiley.zip" "$SMILEY_ZIP"
  curl -fL --progress-bar -o "$tmp/noto.ttf" "$GF/notosanssc/NotoSansSC%5Bwght%5D.ttf"
  curl -fL --progress-bar -o "$tmp/anton.ttf" "$GF/anton/Anton-Regular.ttf"
  printf '%s  %s\n' "$SMILEY_SHA256" "$tmp/smiley.zip" "$NOTO_SHA256" "$tmp/noto.ttf" "$ANTON_SHA256" "$tmp/anton.ttf" | sha256sum -c --quiet -
  python3 -c 'import sys, zipfile; open(sys.argv[2], "wb").write(zipfile.ZipFile(sys.argv[1]).read("SmileySans-Oblique.ttf"))' "$tmp/smiley.zip" fonts/SmileySans-Oblique.ttf
  mv "$tmp/anton.ttf" fonts/Anton-Regular.ttf
  # 可变字体不进 client/（会被整个打进包里）：subset_font.py 从这儿切出 SansSC-Semi / SansSC-Black 两档
  mkdir -p ../tools/.fonts
  mv "$tmp/noto.ttf" ../tools/.fonts/NotoSansSC-wght.ttf
  rm -rf "$tmp"
fi
echo "✓ 完成。用 Godot 4.7.2 打开 client/project.godot 让它导入一次资源。"
