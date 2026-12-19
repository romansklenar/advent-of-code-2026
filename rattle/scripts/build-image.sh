#!/usr/bin/env bash
# Runs on your machine: rebuilds from scratch the VM image that scripts/check.sh and the benchmarks
# start from. A temporary VM (Shielded VM, which the project's policy requires) runs
# scripts/vm-setup.sh (the bootstrap, ~2.5 h) and scripts/bench-setup.sh, builds the port once so
# that the image carries the checked standard library in Bazel's cache, and becomes an image in the
# family `aoc-rattle`; then it is deleted. Neither inputs nor answers go into the image.
# Needs rattle/vm.env.
#
#   scripts/build-image.sh [IMAGE_NAME]     default: rattle-toolchain-<Rattle commit>
set -euo pipefail
port=$(cd "$(dirname "$0")/.." && pwd)
# shellcheck source=/dev/null
[ -f "$port/vm.env" ] && . "$port/vm.env"
: "${RATTLE_PROJECT:?set it in rattle/vm.env}" "${RATTLE_ZONE:?}"
commit=$(grep -m1 '^RATTLE_COMMIT=' "$port/scripts/vm-setup.sh" | cut -d= -f2 | cut -c1-7)
image=${1:-rattle-toolchain-$commit}
vm=rattle-image-build
G=(--project "$RATTLE_PROJECT" --quiet)
ssh_vm() { gcloud compute ssh "$vm" "${G[@]}" --zone "$RATTLE_ZONE" --command "$1"; }

gcloud compute instances create "$vm" "${G[@]}" --zone "$RATTLE_ZONE" \
  --machine-type n2-standard-32 --image-family ubuntu-2404-lts-amd64 --image-project ubuntu-os-cloud \
  --boot-disk-size 60GB --boot-disk-type pd-balanced --subnet default \
  --shielded-secure-boot --shielded-vtpm --shielded-integrity-monitoring \
  --metadata enable-oslogin=TRUE --no-service-account --no-scopes --labels purpose=aoc-rattle \
  --max-run-duration 8h --instance-termination-action STOP
sleep 60

# The two setup scripts, one after the other, detached; then poll for their marker files.
gcloud compute scp "$port/scripts/vm-setup.sh" "$port/scripts/bench-setup.sh" "$vm:" "${G[@]}" --zone "$RATTLE_ZONE"
ssh_vm 'chmod +x vm-setup.sh bench-setup.sh; nohup sh -c "./vm-setup.sh > setup.log 2>&1 && ./bench-setup.sh > bench-setup.log 2>&1" < /dev/null > /dev/null 2>&1 &'
until state=$(ssh_vm 'ls ~/BENCH-READY ~/FAILED ~/BENCH-FAILED 2>/dev/null' 2>/dev/null) && [ -n "$state" ]; do
  sleep 300
done
case "$state" in *FAILED*) echo "setup failed: see setup.log / bench-setup.log on $vm"; exit 1;; esac

# The port (no inputs), built once so that the checked library is in Bazel's cache.
COPYFILE_DISABLE=1 tar --no-xattrs -C "$port" -cz --exclude ./toolchain --exclude './bazel-*' \
    --exclude ./out --exclude ./vm.env . |
  ssh_vm 'mkdir -p ~/aoc/rattle && tar -C ~/aoc/rattle -xzf - && ln -sfn ~/rattle-src/rattle ~/aoc/rattle/toolchain
          cd ~/aoc/rattle && bazel build //... && bazel shutdown; rm -f ~/*.log ~/DONE ~/BENCH-READY'

gcloud compute instances stop "$vm" "${G[@]}" --zone "$RATTLE_ZONE"
gcloud compute images create "$image" "${G[@]}" --source-disk "$vm" --source-disk-zone "$RATTLE_ZONE" \
  --family aoc-rattle --labels purpose=aoc-rattle \
  --description "Rattle $commit bootstrapped, Bazel cache, Go/Ruby/Rust/Spinel toolchains"
gcloud compute instances delete "$vm" "${G[@]}" --zone "$RATTLE_ZONE" --delete-disks=all
echo "image $image is ready in the family aoc-rattle"
