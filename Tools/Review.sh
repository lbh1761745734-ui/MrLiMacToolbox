#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
bash build.sh art
build/Artboard.app/Contents/MacOS/Toolbox "$PWD/build/Review" --controls
