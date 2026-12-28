#!/usr/bin/env bash
# Installs the tools pinned in mise.toml into elixir/.toolchain/ and nowhere else: mise's data, cache,
# state and configuration directories all point there. To uninstall, delete elixir/.toolchain/.
set -euo pipefail
cd "$(dirname "$0")/.."
toolchain="$PWD/.toolchain"
export MISE_DATA_DIR="$toolchain/mise" MISE_CACHE_DIR="$toolchain/cache" MISE_STATE_DIR="$toolchain/state"
# An empty configuration, so that the tools of the user's own global one are not installed here too.
export MISE_CONFIG_DIR="$toolchain/config" MISE_GLOBAL_CONFIG_FILE="$toolchain/config/config.toml"
export MISE_CEILING_PATHS="$(dirname "$PWD")" MISE_TRUSTED_CONFIG_PATHS="$PWD"
# Rather fail than compile Erlang from source, which takes long and needs many libraries.
export MISE_ERLANG_COMPILE=false
# Elixir's own directories, in case the installation starts it.
export MIX_HOME="$toolchain/mix" HEX_HOME="$toolchain/hex"
mkdir -p "$MISE_CONFIG_DIR"
mise install --yes
mise ls --current
for tool in erlang elixir; do ln -sfn "$(mise where "$tool")" "$toolchain/$tool"; done
