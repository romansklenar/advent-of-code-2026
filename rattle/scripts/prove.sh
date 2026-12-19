#!/usr/bin/env bash
# Runs on your machine: uploads the port to the VM and rechecks one day's proofs there with
# `bazel run //dayNN:dayNN.dev` (incremental; prints each open goal and the facts it may use).
# Extra arguments go to the checker, e.g. `scripts/prove.sh 02 --only travel`.
set -euo pipefail
port=$(cd "$(dirname "$0")/.." && pwd)
# shellcheck source=/dev/null
[ -f "$port/vm.env" ] && . "$port/vm.env"
: "${RATTLE_PROJECT:?set it in rattle/vm.env}" "${RATTLE_ZONE:?}" "${RATTLE_VM:?}"
day=$1; shift
vm() { gcloud compute ssh "$RATTLE_VM" --project "$RATTLE_PROJECT" --zone "$RATTLE_ZONE" --quiet --command "$1"; }
COPYFILE_DISABLE=1 tar --no-xattrs -C "$port" -cz --exclude ./toolchain --exclude './bazel-*' \
    --exclude ./out --exclude ./vm.env . |
  vm 'mkdir -p ~/aoc/rattle && tar -C ~/aoc/rattle -xzf - && ln -sfn ~/rattle-src/rattle ~/aoc/rattle/toolchain'
extra=""
[ $# -gt 0 ] && extra="-- $*"
vm "cd ~/aoc/rattle && bazel run --ui_event_filters=-info,-progress --noshow_progress //day$day:day$day.dev $extra 2>&1"
