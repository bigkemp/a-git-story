#!/usr/bin/env bash
# Exports the Web build and packs it for hosts that serve only plain web file types:
# the wasm is gzipped and both it and the .pck are written as base64 .txt (see tools/web_shell.html).
# Usage: tools/build_web.sh <godot binary> <out dir>
set -euo pipefail
GODOT="$1"; OUT="$2"
cd "$(dirname "$0")/.."
rm -rf build/web && mkdir -p build/web "$OUT"
"$GODOT" --headless --export-release "Web" build/web/index.html
gzip -9 -c build/web/index.wasm | base64 -w0 > "$OUT/index.wasm.txt"
base64 -w0 build/web/index.pck > "$OUT/index.pck.txt"
cp tools/vendor/peerjs.min.js "$OUT/"
cp build/web/index.js build/web/index.audio.worklet.js build/web/index.audio.position.worklet.js build/web/index*.png "$OUT/"
sed -e "s/\$BUILD_ID/$(date +%s)/" -e "s/\$WASM_TXT_SIZE/$(stat -c%s "$OUT/index.wasm.txt")/" -e "s/\$PCK_TXT_SIZE/$(stat -c%s "$OUT/index.pck.txt")/" build/web/index.html > "$OUT/index.html"
echo "packed into $OUT"
