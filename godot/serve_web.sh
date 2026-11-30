#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PORT="${PORT:-8099}"
echo "Serving $ROOT/build/web at http://0.0.0.0:$PORT/"
exec python3 -m http.server "$PORT" --bind 0.0.0.0 --directory "$ROOT/build/web"
