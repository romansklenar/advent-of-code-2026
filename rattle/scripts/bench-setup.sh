#!/usr/bin/env bash
# Runs ON the benchmark VM (Ubuntu 24.04, after vm-setup.sh): installs every language's toolchain
# at the versions the repo pins: Go 1.27.5, Ruby 4.0.10 (YJIT) with mise, Rust stable (rustup is
# there already), and Spinel at the commit the Ruby port's CI uses. Writes ~/BENCH-READY or
# ~/BENCH-FAILED.
set -euxo pipefail
GO_VERSION=1.27.5
GO_SHA256=174b28eaedab04ef98bf14ee72d24122d14f66fcde618c76028b61d9f88fff91
SPINEL_COMMIT=7f5ce427d7
rm -f ~/BENCH-READY ~/BENCH-FAILED
trap 'echo "exit $?" > ~/BENCH-FAILED' ERR
export DEBIAN_FRONTEND=noninteractive
sudo apt-get update -q
sudo apt-get install -y -q build-essential git curl libssl-dev libyaml-dev zlib1g-dev libffi-dev \
  libreadline-dev libgmp-dev pkg-config
# Go
curl -fsSL -o /tmp/go.tgz "https://go.dev/dl/go$GO_VERSION.linux-amd64.tar.gz"
echo "$GO_SHA256  /tmp/go.tgz" | sha256sum -c -
sudo rm -rf /usr/local/go && sudo tar -C /usr/local -xzf /tmp/go.tgz
/usr/local/go/bin/go version
# Rust (stable, for the Rust port and Ruby's YJIT)
. ~/.cargo/env
rustup toolchain install stable --profile minimal
rustup default stable
# Ruby with mise
[ -x ~/.local/bin/mise ] || curl -fsSL https://mise.run | sh
~/.local/bin/mise install ruby@4.0.10
~/.local/share/mise/installs/ruby/4.0.10/bin/ruby --yjit -e 'p RubyVM::YJIT.enabled?'
# Spinel (its build runs ruby)
export PATH="$HOME/.local/share/mise/installs/ruby/4.0.10/bin:$PATH"
if [ ! -x ~/spinel/bin/spinel ]; then
  rm -rf ~/spinel && git clone -q https://github.com/matz/spinel ~/spinel
  git -C ~/spinel checkout -q "$SPINEL_COMMIT"
  (cd ~/spinel && make deps && make)
fi
touch ~/BENCH-READY
