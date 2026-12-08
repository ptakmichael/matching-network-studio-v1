#!/bin/bash
# Run MATLAB R2025b in batch from WSL: tools/mlrun.sh "matlab command"
D=$(cd "$(dirname "$0")/.." && pwd)
WP=$(wslpath -w "$D")
"/mnt/c/Program Files/MATLAB/R2025b/bin/matlab.exe" -batch "cd('$WP'); addpath('$WP'); addpath(fullfile('$WP','tools')); $1" 2>&1 | grep -v "change notification"
