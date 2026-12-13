#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"
export FRAMES="$(seq 0 59)"
export SAMPLES=7 SIZE=640 DEST=final BLEND=1
bash run.sh
