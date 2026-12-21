#!/usr/bin/env bash
# Up bản build lên itch.io bằng butler (công cụ chính thức của itch). Dùng chung cho trang nháp (ci.yml) và trang
# chính (release_itch.yml) để hai nơi up giống hệt nhau.
# Cách dùng: BUTLER_API_KEY=... dev/ci/itch_push.sh <thư mục có web/ và windows/> <user/game> <mã phiên bản>
# Kênh: "web" (tick "played in the browser" một lần trên trang Edit của itch) và "windows".

set -euo pipefail

SRC="$1"
TARGET="$2"
VERSION="$3"

if [ -z "${BUTLER_API_KEY:-}" ]; then
	echo "::error::Thiếu secret BUTLER_API_KEY (GitHub > Settings > Secrets and variables > Actions)"
	exit 1
fi
test -s "$SRC/web/index.html"
test -s "$SRC/windows/Foxy.exe"

# Bản mới nhất của butler từ máy chủ chính thức của itch
curl -fsSL -o /tmp/butler.zip https://broth.itch.zone/butler/linux-amd64/LATEST/archive/default
unzip -oq /tmp/butler.zip -d /tmp/butler
chmod +x /tmp/butler/butler
/tmp/butler/butler -V

/tmp/butler/butler push "$SRC/web" "$TARGET:web" --userversion "$VERSION"
/tmp/butler/butler push "$SRC/windows" "$TARGET:windows" --userversion "$VERSION"
