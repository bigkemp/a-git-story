#!/usr/bin/env bash
# Exports the Web build. The narrator's clips stay out of the game data: they are copied next to
# the page as voice/<key>.mp3 and fetched a chapter at a time (Sfx.prefetch).
#   PACK=gz (default): index.wasm.gz / index.pck.gz, for GitHub Pages (unpacked by the page).
#   PACK=txt: wasm gzipped and both written as base64 .txt, for hosts that serve only plain
#             web file types and cap files at 32 MB (the old claude.ai artifact copy).
# Usage: [PACK=gz|txt] tools/build_web.sh <godot binary> <out dir>
set -euo pipefail
GODOT="$1"; OUT="$2"; PACK="${PACK:-gz}"
cd "$(dirname "$0")/.."
# Which lines have a recorded clip (the web build can't look inside its own voice folder).
ls assets/voice/*.mp3 | xargs -n1 basename | sed 's/\.mp3$//' | sort > assets/voice/clips.txt
rm -rf build/web && mkdir -p build/web "$OUT/voice"
"$GODOT" --headless --export-release "Web" build/web/index.html
cp assets/voice/*.mp3 "$OUT/voice/"
if [ "$PACK" = txt ]; then
	gzip -9 -c build/web/index.wasm | base64 -w0 > "$OUT/index.wasm.txt"
	base64 -w0 build/web/index.pck > "$OUT/index.pck.txt"
	WASM=index.wasm.txt; PCK=index.pck.txt
else
	gzip -9 -c build/web/index.wasm > "$OUT/index.wasm.gz"
	gzip -9 -c build/web/index.pck > "$OUT/index.pck.gz"
	WASM=index.wasm.gz; PCK=index.pck.gz
fi
cp build/web/index.js build/web/index.audio.worklet.js build/web/index.audio.position.worklet.js build/web/index*.png "$OUT/"
sed -e "s/\$BUILD_ID/$(date +%s)/" -e "s/\$PACK/$PACK/" \
	-e "s/\$WASM_SIZE/$(stat -c%s "$OUT/$WASM")/" -e "s/\$PCK_SIZE/$(stat -c%s "$OUT/$PCK")/" \
	build/web/index.html > "$OUT/index.html"
echo "packed ($PACK) into $OUT: $(du -sh "$OUT/$WASM" | cut -f1) engine, $(du -sh "$OUT/$PCK" | cut -f1) game data, $(ls "$OUT/voice" | wc -l) voice clips"
