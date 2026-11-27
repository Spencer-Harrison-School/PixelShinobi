#!/usr/bin/env bash
set -euo pipefail

if [[ -z "${GODOT:-}" ]]; then
    echo 'Set GODOT to the Godot 4.7 console executable.' >&2
    exit 1
fi

project_path="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/../game" && pwd)"
"$GODOT" --headless --path "$project_path" --import
cd -- "$project_path"
exec "$GODOT" --headless --path "$project_path" -s addons/gut/gut_cmdln.gd -gexit "$@"
