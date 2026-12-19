#!/usr/bin/env bash
# Runs on your machine, once after the VM has bootstrapped the compiler: downloads the static
# `rattle` executable and the standard library's compiled crates into out/toolchain (gitignored),
# for scripts/local.sh.
set -euo pipefail
port=$(cd "$(dirname "$0")/.." && pwd)
# shellcheck source=/dev/null
[ -f "$port/vm.env" ] && . "$port/vm.env"
: "${RATTLE_PROJECT:?set it in rattle/vm.env}" "${RATTLE_ZONE:?}" "${RATTLE_VM:?}"
crates="core os access heap global alloc std"
rm -rf "$port/out/toolchain" && mkdir -p "$port/out/toolchain"
gcloud compute ssh "$RATTLE_VM" --project "$RATTLE_PROJECT" --zone "$RATTLE_ZONE" --quiet --command "
  set -e; cd ~/rattle-src/rattle
  bazel build --output_groups=code $(printf ' //library/%s' $crates) 1>&2
  tar -chzf - build/rattle $(printf ' bazel-bin/library/%s/*.rt?' $crates)" |
  tar -xzf - -C "$port/out/toolchain"
du -sh "$port/out/toolchain"
