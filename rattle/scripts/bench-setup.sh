#!/usr/bin/env bash
# Runs ON the benchmark VM (Ubuntu 24.04, after vm-setup.sh): installs every language's toolchain
# at the versions the repo pins: Go 1.27.5, Swift 6.4.2, JDK 25 with Gradle for Kotlin, Python 3.15.3, Erlang/OTP 29.2.1 with Elixir 1.20.5, Node 26.15.1 for Elm, Ruby 4.1.0 (YJIT) with mise, Rust stable
# (rustup is there already), and Spinel at the commit the Ruby port's CI uses. Writes ~/BENCH-READY or
# ~/BENCH-FAILED.
set -euxo pipefail
GO_VERSION=1.27.5
GO_SHA256=174b28eaedab04ef98bf14ee72d24122d14f66fcde618c76028b61d9f88fff91
SPINEL_COMMIT=7f5ce427d7
SWIFT_VERSION=6.4.2
SWIFT_SHA256=2e9ebec040ad459dd89a6d093a02d8314939135104850fae4d5c0f174fb3ba8c
JDK_VERSION=25.0.5.1_2
JDK_SHA256=760f91b22c3efc9bd1b64ff950598231be82928cc807e30691a0e7a2995a62c0
GRADLE_VERSION=9.8.1
GRADLE_SHA256=dce76f55f8e251a3a1f130eb120f30b3d271de2b76c9b0729d316b5a1b6dc01f
PYTHON_VERSION=3.15.3
PYTHON_BUILD=20261215
PYTHON_SHA256=8b24d2ebd7326059c68fabc9101526523421fc54b3a56e89e77b113111677da5
OTP_VERSION=29.2.1
OTP_SHA256=7f2e7c33a3435b7c23f2c79f0b7d4901ae9fe06a63d0b3d7732d7267727bbe17
ELIXIR_VERSION=1.20.5-otp-29
ELIXIR_SHA256=f424d6f0bb710a1d4898f2645d8ad6cab3f5eab8d71848c0dda2579d3a8e8a06
NODE_VERSION=26.15.1
NODE_SHA256=1866b4e5a0116e006cdffd40c32980429760613406df18fa5e8900efd0a662cd
rm -f ~/BENCH-READY ~/BENCH-FAILED
trap 'echo "exit $?" > ~/BENCH-FAILED' ERR
export DEBIAN_FRONTEND=noninteractive
sudo apt-get update -q
sudo apt-get install -y -q build-essential git curl libssl-dev libyaml-dev zlib1g-dev libffi-dev \
  libreadline-dev libgmp-dev pkg-config \
  binutils libcurl4-openssl-dev libedit2 libgcc-13-dev libncurses-dev libpython3-dev libsqlite3-0 \
  libstdc++-13-dev libxml2-dev libz3-dev tzdata
# Go
curl -fsSL -o /tmp/go.tgz "https://go.dev/dl/go$GO_VERSION.linux-amd64.tar.gz"
echo "$GO_SHA256  /tmp/go.tgz" | sha256sum -c -
sudo rm -rf /usr/local/go && sudo tar -C /usr/local -xzf /tmp/go.tgz
/usr/local/go/bin/go version
# Swift
if [ ! -x /opt/swift/usr/bin/swift ]; then
  swift="swift-$SWIFT_VERSION-RELEASE"
  curl -fsSL -o /tmp/swift.tgz \
    "https://download.swift.org/swift-$SWIFT_VERSION-release/ubuntu2404/$swift/$swift-ubuntu24.04.tar.gz"
  echo "$SWIFT_SHA256  /tmp/swift.tgz" | sha256sum -c -
  sudo mkdir -p /opt/swift && sudo tar -C /opt/swift --strip-components=1 -xzf /tmp/swift.tgz
  rm /tmp/swift.tgz
fi
/opt/swift/usr/bin/swift --version
# Kotlin: the JDK and Gradle, which downloads the Kotlin compilers itself (Kotlin/Native too)
if [ ! -x /opt/jdk/bin/java ]; then
  curl -fsSL -o /tmp/jdk.tgz \
    "https://github.com/adoptium/temurin25-binaries/releases/download/jdk-${JDK_VERSION/_/%2B}/OpenJDK25U-jdk_x64_linux_hotspot_$JDK_VERSION.tar.gz"
  echo "$JDK_SHA256  /tmp/jdk.tgz" | sha256sum -c -
  sudo mkdir -p /opt/jdk && sudo tar -C /opt/jdk --strip-components=1 -xzf /tmp/jdk.tgz
  rm /tmp/jdk.tgz
fi
/opt/jdk/bin/java -version
if [ ! -x "/opt/gradle-$GRADLE_VERSION/bin/gradle" ]; then
  curl -fsSL -o /tmp/gradle.zip "https://services.gradle.org/distributions/gradle-$GRADLE_VERSION-bin.zip"
  echo "$GRADLE_SHA256  /tmp/gradle.zip" | sha256sum -c -
  sudo python3 -m zipfile -e /tmp/gradle.zip /opt && sudo chmod +x "/opt/gradle-$GRADLE_VERSION/bin/gradle"
  rm /tmp/gradle.zip
fi
# Python: the build that mise installs too (PGO and LTO, the JIT built in but off)
if [ ! -x /opt/python/bin/python3 ]; then
  curl -fsSL -o /tmp/python.tgz \
    "https://github.com/astral-sh/python-build-standalone/releases/download/$PYTHON_BUILD/cpython-$PYTHON_VERSION+$PYTHON_BUILD-x86_64-unknown-linux-gnu-install_only_stripped.tar.gz"
  echo "$PYTHON_SHA256  /tmp/python.tgz" | sha256sum -c -
  sudo mkdir -p /opt/python && sudo tar -C /opt/python --strip-components=1 -xzf /tmp/python.tgz
  rm /tmp/python.tgz
  # The archive has no bytecode, and only root may write it here: without this every start compiles the library again.
  sudo /opt/python/bin/python3 -m compileall -q /opt/python/lib || true
fi
PYTHON_JIT=1 /opt/python/bin/python3 -c 'import sys; print(sys.version); assert sys._jit.is_enabled()'
# Elixir on Erlang/OTP: the builds that mise installs too
if [ ! -x /opt/erlang/bin/erl ]; then
  curl -fsSL -o /tmp/otp.tgz "https://builds.hex.pm/builds/otp/amd64/ubuntu-24.04/OTP-$OTP_VERSION.tar.gz"
  echo "$OTP_SHA256  /tmp/otp.tgz" | sha256sum -c -
  sudo mkdir -p /opt/erlang && sudo tar -C /opt/erlang --strip-components=1 -xzf /tmp/otp.tgz
  (cd /opt/erlang && sudo ./Install -minimal /opt/erlang)
  rm /tmp/otp.tgz
fi
if [ ! -x /opt/elixir/bin/elixir ]; then
  curl -fsSL -o /tmp/elixir.zip "https://builds.hex.pm/builds/elixir/v$ELIXIR_VERSION.zip"
  echo "$ELIXIR_SHA256  /tmp/elixir.zip" | sha256sum -c -
  sudo mkdir -p /opt/elixir && sudo python3 -m zipfile -e /tmp/elixir.zip /opt/elixir && sudo chmod +x /opt/elixir/bin/*
  rm /tmp/elixir.zip
fi
PATH="/opt/erlang/bin:$PATH" /opt/elixir/bin/elixir -e ':jit = :erlang.system_info(:emu_flavor); IO.puts(System.version())'
# Elm: Node here; the compiler comes from npm with bench-vm.sh, at the versions of elm/tools/package-lock.json
if [ ! -x /opt/node/bin/node ]; then
  curl -fsSL -o /tmp/node.tgz "https://nodejs.org/dist/v$NODE_VERSION/node-v$NODE_VERSION-linux-x64.tar.gz"
  echo "$NODE_SHA256  /tmp/node.tgz" | sha256sum -c -
  sudo mkdir -p /opt/node && sudo tar -C /opt/node --strip-components=1 -xzf /tmp/node.tgz
  rm /tmp/node.tgz
fi
/opt/node/bin/node --version
# Rust (stable, for the Rust port and Ruby's YJIT)
. ~/.cargo/env
rustup toolchain install stable --profile minimal
rustup default stable
# Ruby with mise
[ -x ~/.local/bin/mise ] || curl -fsSL https://mise.run | sh
~/.local/bin/mise install ruby@4.1.0
~/.local/share/mise/installs/ruby/4.1.0/bin/ruby --yjit -e 'p RubyVM::YJIT.enabled?'
# Spinel (its build runs ruby)
export PATH="$HOME/.local/share/mise/installs/ruby/4.1.0/bin:$PATH"
if [ ! -x ~/spinel/bin/spinel ]; then
  rm -rf ~/spinel && git clone -q https://github.com/matz/spinel ~/spinel
  git -C ~/spinel checkout -q "$SPINEL_COMMIT"
  (cd ~/spinel && make deps && make)
fi
touch ~/BENCH-READY
