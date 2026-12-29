#!/usr/bin/env bash
# Installs Node (mise.toml) and the Elm tools (tools/package-lock.json) into elm/.toolchain/ and nowhere else:
# every directory of mise, npm and Elm points there. To uninstall, delete elm/.toolchain/.
set -euo pipefail
cd "$(dirname "$0")/.."
toolchain="$PWD/.toolchain"
export MISE_DATA_DIR="$toolchain/mise" MISE_CACHE_DIR="$toolchain/cache" MISE_STATE_DIR="$toolchain/state"
# An empty configuration, so that the tools of the user's own global one are not installed here too.
export MISE_CONFIG_DIR="$toolchain/config" MISE_GLOBAL_CONFIG_FILE="$toolchain/config/config.toml"
export MISE_CEILING_PATHS="$(dirname "$PWD")" MISE_TRUSTED_CONFIG_PATHS="$PWD"
export npm_config_cache="$toolchain/npm-cache" npm_config_userconfig="$toolchain/config/npmrc"
export npm_config_update_notifier=false ELM_HOME="$toolchain/elm-home"
mkdir -p "$MISE_CONFIG_DIR" "$ELM_HOME" "$toolchain/tools"
mise install --yes
ln -sfn "$(mise where node)" "$toolchain/node"
export PATH="$toolchain/node/bin:$PATH"
cp tools/package.json tools/package-lock.json "$toolchain/tools/"
npm ci --prefix "$toolchain/tools" --no-audit --no-fund
