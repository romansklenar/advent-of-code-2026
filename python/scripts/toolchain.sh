#!/usr/bin/env bash
# Installs the tools pinned in mise.toml and requirements-dev.txt into python/.toolchain/ and nowhere else:
# the data, cache, state and configuration directories of mise and pip all point there. To uninstall,
# delete python/.toolchain/.
set -euo pipefail
cd "$(dirname "$0")/.."
toolchain="$PWD/.toolchain"
export MISE_DATA_DIR="$toolchain/mise" MISE_CACHE_DIR="$toolchain/cache" MISE_STATE_DIR="$toolchain/state"
# An empty configuration, so that the tools of the user's own global one are not installed here too.
export MISE_CONFIG_DIR="$toolchain/config" MISE_GLOBAL_CONFIG_FILE="$toolchain/config/config.toml"
export MISE_CEILING_PATHS="$(dirname "$PWD")" MISE_TRUSTED_CONFIG_PATHS="$PWD"
export MISE_PYTHON_DEFAULT_PACKAGES_FILE="$toolchain/config/no-default-packages"
export PIP_CACHE_DIR="$toolchain/cache/pip" PIP_CONFIG_FILE=/dev/null PIP_DISABLE_PIP_VERSION_CHECK=1
mkdir -p "$MISE_CONFIG_DIR"
mise install --yes
mise ls --current
ln -sfn "$(mise where python)" "$toolchain/python"
"$toolchain/python/bin/python3" -m venv "$toolchain/venv"
"$toolchain/venv/bin/python" -m pip install --quiet --requirement requirements-dev.txt
