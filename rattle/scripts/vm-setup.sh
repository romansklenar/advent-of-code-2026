#!/usr/bin/env bash
# Runs ON the x86-64 Linux VM (Ubuntu 24.04): installs the tools, checks out Rattle at a pinned
# commit and bootstraps its compiler (hours). Writes ~/DONE or ~/FAILED when it ends.
# Start it detached: nohup ./vm-setup.sh > setup.log 2>&1 < /dev/null &
set -euxo pipefail
RATTLE_COMMIT=3237c1496bb7566637d2bacf51c67d8c984d4e56
BAZELISK_VERSION=v1.31.0
BAZELISK_SHA256=37c6c243a5a0d2cb6a16a74012c108c47ae9eb5c0455251881e66e7f393a4ce1

cd ~
rm -f DONE FAILED
trap 'echo "exit $?" > ~/FAILED' ERR
grep -q -w avx2 /proc/cpuinfo || { echo "Rattle needs AVX2"; false; }

export DEBIAN_FRONTEND=noninteractive
sudo apt-get update -q
sudo apt-get install -y -q build-essential git curl ca-certificates

if ! command -v rustup > /dev/null && [ ! -x ~/.cargo/bin/rustup ]; then
  curl --proto '=https' --tlsv1.2 -fsSL https://sh.rustup.rs | sh -s -- -y --profile minimal
fi
. ~/.cargo/env

curl -fsSL -o /tmp/bazelisk "https://github.com/bazelbuild/bazelisk/releases/download/$BAZELISK_VERSION/bazelisk-linux-amd64"
echo "$BAZELISK_SHA256  /tmp/bazelisk" | sha256sum -c -
sudo install -m 755 /tmp/bazelisk /usr/local/bin/bazel

if [ ! -d rattle-src ]; then
  git init -q rattle-src
  git -C rattle-src remote add origin https://github.com/anthropics/rattle.git
  git -C rattle-src fetch -q --depth 1 origin "$RATTLE_COMMIT"
  git -C rattle-src checkout -q FETCH_HEAD
fi
(cd rattle-src/antt && rustup target add x86_64-unknown-linux-musl)
if [ ! -x rattle-src/rattle/build/rattle ]; then
  (cd rattle-src/rattle && time ./bootstrap.sh)
fi
rattle-src/rattle/build/rattle --version || ls -la rattle-src/rattle/build/rattle
touch ~/DONE
