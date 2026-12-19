#!/usr/bin/env bash
# Runs on your machine. Rattle builds only on x86-64 Linux, so this copies the port and the inputs
# to the VM named in rattle/vm.env, builds (and proves) every day there, runs its tests, solves the
# real inputs, and compares the answers HERE with data/answers.txt, which never leaves this machine.
#
#   scripts/check.sh            every day
#   scripts/check.sh 01 03      some days
#   UNPROVED=1 scripts/check.sh skip the proofs (faster; no verdict)
set -euo pipefail

port=$(cd "$(dirname "$0")/.." && pwd)
data=${AOC_DATA:-$port/../data}
# In a git worktree the gitignored inputs live in the main checkout.
[ -f "$data/answers.txt" ] || data="$(cd "$port" && cd "$(git rev-parse --git-common-dir)/.." && pwd)/data"
# shellcheck source=/dev/null
[ -f "$port/vm.env" ] && . "$port/vm.env"
: "${RATTLE_PROJECT:?set it in rattle/vm.env}" "${RATTLE_ZONE:?}" "${RATTLE_VM:?}"

vm() {
  gcloud compute ssh "$RATTLE_VM" --project "$RATTLE_PROJECT" --zone "$RATTLE_ZONE" --quiet --command "$1"
}

if [ $# -gt 0 ]; then days=("$@"); else
  days=()
  for dir in "$port"/day??; do days+=("${dir##*/day}"); done
fi

echo "== upload: the port, data/examples and data/inputs (no answers, no puzzles)"
COPYFILE_DISABLE=1 tar --no-xattrs -C "$port" -cz --exclude ./toolchain --exclude './bazel-*' --exclude ./out \
    --exclude ./vm.env . |
  vm 'rm -rf ~/aoc/rattle && mkdir -p ~/aoc/rattle && tar -C ~/aoc/rattle -xzf - \
      && ln -sfn ~/rattle-src/rattle ~/aoc/rattle/toolchain'
inputs=examples
[ -d "$data/inputs" ] && inputs="examples inputs"
# shellcheck disable=SC2086
COPYFILE_DISABLE=1 tar --no-xattrs -C "$data" -cz $inputs | vm 'mkdir -p ~/aoc/data && tar -C ~/aoc/data -xzf -'

targets="" tests=""
for d in "${days[@]}"; do targets+=" //day$d"; tests+=" //day$d:day${d}_test"; done
flags=""
[ -n "${UNPROVED:-}" ] && flags="--@rattle//bazel:proved=False"

mkdir -p "$port/out"
echo "== build, test and solve on $RATTLE_VM:${days[*]}"
vm "set -e; cd ~/aoc/rattle
    bazel build $flags $targets 1>&2
    bazel test $flags $tests 1>&2
    for d in ${days[*]}; do
      if [ -f ~/aoc/data/inputs/\$d.txt ]; then
        start=\$(date +%s%N)
        bazel-bin/day\$d/day\$d < ~/aoc/data/inputs/\$d.txt || echo \"\$d ? failed (exit \$?)\"
        echo \"# day \$d: \$(( (\$(date +%s%N) - start) / 1000000 )) ms\" 1>&2
      fi
    done" > "$port/out/answers.txt"

echo "== compare with data/answers.txt"
status=0
for d in "${days[@]}"; do
  while read -r day part answer; do
    [ "$day" = "$d" ] || continue
    got=$(awk -v d="$day" -v p="$part" '$1 == d && $2 == p { $1 = $2 = ""; sub(/^  /, ""); print }' "$port/out/answers.txt")
    if [ "$got" = "$answer" ]; then echo "day $day part $part: ok"
    elif [ -z "$got" ]; then echo "day $day part $part: MISSING"; status=1
    else echo "day $day part $part: WRONG"; status=1
    fi
  done < <(grep -v '^#' "$data/answers.txt")
done
exit $status
