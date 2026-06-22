#!/bin/bash
# Rebuilds and launches CutePaste.
set -euo pipefail
cd "$(dirname "$0")"

# Quit any running instance first so the new build takes over.
osascript -e 'tell application "CutePaste" to quit' >/dev/null 2>&1 || true
pkill -x CutePaste >/dev/null 2>&1 || true

./build.sh
open "build/CutePaste.app"
echo "Launched. Look for the 🐾 icon in your menu bar."
