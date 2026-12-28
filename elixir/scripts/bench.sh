#!/usr/bin/env bash
# Warm benchmarks, one after another, each version in a virtual machine of its own, so that none inherits the
# memory or the loaded code of another: scripts/bench.sh [--no-naive] <command that runs the program> -- [day ...]
set -euo pipefail
skip='^$'
if [ "$1" = --no-naive ]; then skip=' naive$'; shift; fi
command=()
while [ "$1" != -- ]; do command+=("$1"); shift; done
shift
uptime
"${command[@]}" bench --list "$@" | { grep -v "$skip" || true; } | while read -r day part version; do
  "${command[@]}" bench "$day" "$part" "$version" < /dev/null
done
uptime
