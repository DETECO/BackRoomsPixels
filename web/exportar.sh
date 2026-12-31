#!/bin/sh
set -eu
project="$(CDPATH='' cd -- "$(dirname -- "$0")/.." && pwd)"
destination="${1:-$project/exports/web}"
mkdir -p -- "$destination"
destination="$(CDPATH='' cd -- "$destination" && pwd)"
"${GODOT:-godot}" --headless --path "$project" --export-release Web "$destination/index.html"
python3 "$project/web/versionar.py" "$destination"
install -m 644 "$project"/web/iconos/* "$project/web/manifest.webmanifest" "$destination/"
