#!/bin/bash
set -eu
export OMP_NUM_THREADS=3
export OPENBLAS_NUM_THREADS=3
nice -n 9 blender -t 3 -b --factory-startup -noaudio --python-exit-code 1 --python model.py
