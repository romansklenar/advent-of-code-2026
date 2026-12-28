#!/usr/bin/env bash
# Warm benchmarks, one after another, each version in a process of its own, so that the JIT profile of one
# cannot influence the next: scripts/bench.sh [--no-naive] <command that runs aoc.MainKt> -- [day ...]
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
