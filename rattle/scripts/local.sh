#!/usr/bin/env bash
# Runs on your machine (Apple silicon or x86-64), no VM needed: compiles each day with the real
# Rattle compiler WITHOUT proofs, in an x86-64 Docker container (Rosetta on a Mac, which has the
# AVX2 that Rattle needs), runs it on the real input and compares the answers with
# data/answers.txt (ok, WRONG or MISSING per part; never an answer).
# Needs out/toolchain from scripts/fetch-toolchain.sh. No verdict: scripts/check.sh proves.
#
#   scripts/local.sh [NN…]
set -euo pipefail
port=$(cd "$(dirname "$0")/.." && pwd)
data=${AOC_DATA:-$port/../data}
# In a git worktree the gitignored inputs live in the main checkout.
[ -f "$data/answers.txt" ] || data="$(cd "$port" && cd "$(git rev-parse --git-common-dir)/.." && pwd)/data"
[ -x "$port/out/toolchain/build/rattle" ] || { echo "no out/toolchain: run scripts/fetch-toolchain.sh"; exit 2; }

if [ $# -gt 0 ]; then days=("$@"); else
  days=()
  for dir in "$port"/day??; do days+=("${dir##*/day}"); done
fi

mkdir -p "$port/out/local"
docker run --rm --platform linux/amd64 \
  -v "$port/out/toolchain:/tc:ro" -v "$port:/port:ro" -v "$data/inputs:/inputs:ro" \
  -v "$port/out/local:/out" -w /tc debian:stable-slim bash -c '
  crates=core,os,access,heap,global,alloc,std
  libs=$(for c in ${crates//,/ }; do printf "%s=bazel-bin/library/%s/%s.rti " $c $c $c; done)
  : > /out/answers.txt
  for d in '"${days[*]}"'; do
    s=$(date +%s%N)
    build/rattle build --unproved --crate-name day$d --output /tmp/day$d \
      --library-crates $crates $libs aoc=/port/aoc/src/lib.rt,core,std day$d=/port/day$d/src/main.rt,core,std,aoc 2>&1 | grep -v "^note: this build checks no proof" || true
    [ -x /tmp/day$d ] || { echo "day $d: build FAILED"; continue; }
    b=$(( ($(date +%s%N) - s) / 1000000 )); s=$(date +%s%N)
    [ -f /inputs/$d.txt ] && /tmp/day$d < /inputs/$d.txt >> /out/answers.txt || true
    echo "day $d: build $b ms, run $(( ($(date +%s%N) - s) / 1000000 )) ms"
  done'

status=0
for d in "${days[@]}"; do
  while read -r day part answer; do
    got=$(awk -v d="$day" -v p="$part" '$1 == d && $2 == p { $1 = $2 = ""; sub(/^  /, ""); print }' "$port/out/local/answers.txt")
    if [ "$got" = "$answer" ]; then echo "day $day part $part: ok"
    elif [ -z "$got" ]; then echo "day $day part $part: MISSING"; status=1
    else echo "day $day part $part: WRONG"; status=1
    fi
  done < <(grep -E "^$d " "$data/answers.txt")
done
exit $status
