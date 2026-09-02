#!/bin/zsh

# Source this file before using devecocli, Emulator or hdc from a terminal.
# Override the *_ROOT variables when the tools are installed elsewhere.
AOXIANG_DEVECOSTUDIO_ROOT="${AOXIANG_DEVECOSTUDIO_ROOT:-/Applications/DevEco-Studio.app/Contents}"
AOXIANG_COMMAND_LINE_ROOT="${AOXIANG_COMMAND_LINE_ROOT:-/Users/pano/Documents/command-line-tools}"

export DEVECO_SDK_HOME="${DEVECO_SDK_HOME:-$AOXIANG_DEVECOSTUDIO_ROOT/sdk}"
export HDC_SDK_PATH="${HDC_SDK_PATH:-$AOXIANG_COMMAND_LINE_ROOT/sdk/default/openharmony/toolchains}"
export HDC_HOME="$HDC_SDK_PATH"
export PATH="$AOXIANG_DEVECOSTUDIO_ROOT/tools/emulator:$HDC_SDK_PATH:$AOXIANG_COMMAND_LINE_ROOT/bin:$PATH"

echo "DevEco SDK: $DEVECO_SDK_HOME"
echo "HDC SDK: $HDC_SDK_PATH"
echo "devecocli: $(command -v devecocli 2>/dev/null || echo unavailable)"
echo "Emulator: $(command -v Emulator 2>/dev/null || echo unavailable)"
echo "hdc: $(command -v hdc 2>/dev/null || echo unavailable)"
