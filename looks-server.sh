#!/usr/bin/env bash
# Serves Moondream 2 for the projects' screen checks (tests/vision.js) on
# http://127.0.0.1:8090, listening on loopback only.
#   ./looks-server.sh [dir]     dir defaults to $LOOKS_DIR or ~/llm
# The first run downloads llama.cpp's Vulkan build (35 MB) and Moondream 2's official GGUF
# files (3.5 GB) into dir, and makes a 4-bit copy of its text model (0.9 GB) that, with the
# image encoder, fits a 2 GB graphics card. Later runs only serve.
# The Radeon is used through Vulkan when this user may open /dev/dri/renderD128 (group
# render); otherwise the CPU does the work, about 15-35 s for each new picture, ~1 s for each
# further question about it. LOOKS_PORT changes the port.
set -eu
DIR=${1:-${LOOKS_DIR:-$HOME/llm}}; mkdir -p "$DIR/models"; cd "$DIR"
LLAMA=b13171 HF=https://huggingface.co/ggml-org/moondream2-20250414-GGUF/resolve/main
BIN=llama-$LLAMA M=models
TEXT16=$M/moondream2-text-model-f16_ct-vicuna.gguf TEXT=$M/moondream2-text-model-q4_k_m.gguf
MMPROJ=$M/moondream2-mmproj-f16-20250414.gguf
if [ ! -x "$BIN/llama-server" ]; then
  echo "Downloading llama.cpp $LLAMA (Vulkan build)..." >&2
  curl -fsSL "https://github.com/ggml-org/llama.cpp/releases/download/$LLAMA/llama-$LLAMA-bin-ubuntu-vulkan-x64.tar.gz" | tar xz
fi
for f in "$MMPROJ" "$TEXT16"; do
  [ -f "$TEXT" ] && [ "$f" = "$TEXT16" ] && continue
  [ -f "$f.done" ] || { echo "Downloading $f..." >&2; curl -fsSL -C - -o "$f" "$HF/${f#$M/}" && touch "$f.done"; }
done
if [ ! -f "$TEXT" ]; then
  echo "Making the 4-bit text model (a couple of minutes)..." >&2
  LD_LIBRARY_PATH=$BIN "$BIN/llama-quantize" "$TEXT16" "$TEXT" Q4_K_M >/dev/null 2>&1
fi
# vicuna: the chat template llama.cpp's Moondream conversion expects; tests/vision.js uses the
# raw /completion endpoint with Moondream's own prompt, so this only matters for chat clients
exec env LD_LIBRARY_PATH=$BIN "$BIN/llama-server" --host 127.0.0.1 --port "${LOOKS_PORT:-8090}" \
  -m "$TEXT" --mmproj "$MMPROJ" --alias moondream2 --chat-template vicuna \
  -c 2048 -ngl 99 --threads "$(nproc)" --no-webui
