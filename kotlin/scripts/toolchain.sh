#!/usr/bin/env bash
# Installs the tools pinned in mise.toml into kotlin/.toolchain/ and nowhere else: mise's data, cache,
# state and configuration directories all point there. To uninstall, delete kotlin/.toolchain/.
set -euo pipefail
cd "$(dirname "$0")/.."
toolchain="$PWD/.toolchain"
export MISE_DATA_DIR="$toolchain/mise" MISE_CACHE_DIR="$toolchain/cache" MISE_STATE_DIR="$toolchain/state"
# An empty configuration, so that the tools of the user's own global one are not installed here too.
export MISE_CONFIG_DIR="$toolchain/config" MISE_GLOBAL_CONFIG_FILE="$toolchain/config/config.toml"
export MISE_CEILING_PATHS="$(dirname "$PWD")" MISE_TRUSTED_CONFIG_PATHS="$PWD"
mkdir -p "$MISE_CONFIG_DIR"
mise install --yes
mise ls --current
for tool in java gradle ktlint; do ln -sfn "$(mise where "$tool")" "$toolchain/$tool"; done
