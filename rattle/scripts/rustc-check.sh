#!/usr/bin/env bash
# A quick local check, before the Rattle compiler sees the code: each day is written in Rattle's
# Rust dialect, which is close enough to Rust that plain `rustc` compiles it once the first line,
# `#![dialect(Rust)]`, is dropped. This runs the day's tests and compares its answers on the real
# input with data/answers.txt (ok, WRONG or MISSING per part, and the run time; never an answer).
# Days with plain-Rattle modules (contracts) are skipped: rustc cannot read them.
# It proves nothing about Rattle: scripts/check.sh is the real build.
#
#   scripts/rustc-check.sh 01 02     some days (default: every day)
set -euo pipefail

port=$(cd "$(dirname "$0")/.." && pwd)
data=${AOC_DATA:-$port/../data}
# In a git worktree the gitignored inputs live in the main checkout.
[ -f "$data/answers.txt" ] || data="$(cd "$port" && cd "$(git rev-parse --git-common-dir)/.." && pwd)/data"
# A private directory per run: nobody else can plant a binary in it, and parallel runs do not collide.
work=$(mktemp -d "${TMPDIR:-/tmp}/rattle-rustc.XXXXXX")
trap 'rm -rf "$work"' EXIT

if [ $# -gt 0 ]; then days=("$@"); else
  days=()
  for dir in "$port"/day??; do days+=("${dir##*/day}"); done
fi

# The shared crate that every day uses (its timing loop), compiled once as a library.
tail -n +2 "$port/aoc/src/lib.rt" > "$work/aoc.rs"
rustc --edition 2024 -O --crate-type lib --crate-name aoc -o "$work/libaoc.rlib" "$work/aoc.rs"
aoc=(--extern "aoc=$work/libaoc.rlib" -L "$work")

status=0
for d in "${days[@]}"; do
  src="$port/day$d/src/main.rt"
  if [ -n "$(find "$port/day$d/src" -name '*.rt' ! -name main.rt -print -quit)" ]; then
    echo "day $d: has plain Rattle modules (contracts), which rustc cannot read; use scripts/local.sh"; continue
  fi
  head -1 "$src" | grep -q '^#!\[dialect(Rust)\]$' || { echo "day $d: first line is not #![dialect(Rust)]"; status=1; continue; }
  tail -n +2 "$src" > "$work/day$d.rs"
  rustc --edition 2024 -O --test "${aoc[@]}" -o "$work/day$d-test" "$work/day$d.rs"
  "$work/day$d-test" -q > "$work/day$d-test.log" 2>&1 || { cat "$work/day$d-test.log"; echo "day $d: tests FAILED"; status=1; continue; }
  echo "day $d: $(grep -E '^test result' "$work/day$d-test.log")"
  rustc --edition 2024 -O "${aoc[@]}" -o "$work/day$d" "$work/day$d.rs"
  if [ ! -f "$data/inputs/$d.txt" ]; then echo "day $d: no input"; continue; fi
  start=$(date +%s%N 2>/dev/null || echo 0)
  "$work/day$d" < "$data/inputs/$d.txt" > "$work/day$d.out" || true
  end=$(date +%s%N 2>/dev/null || echo 0)
  while read -r day part answer; do
    got=$(awk -v d="$day" -v p="$part" '$1 == d && $2 == p { $1 = $2 = ""; sub(/^  /, ""); print }' "$work/day$d.out")
    if [ "$got" = "$answer" ]; then echo "day $day part $part: ok"
    elif [ -z "$got" ]; then echo "day $day part $part: MISSING"; status=1
    else echo "day $day part $part: WRONG"; status=1
    fi
  done < <(grep -E "^$d " "$data/answers.txt")
  [ "$start" != 0 ] && echo "day $d: $(( (end - start) / 1000000 )) ms (rustc -O, whole process)"
done
exit $status
