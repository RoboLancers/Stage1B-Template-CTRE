#!/bin/bash
set -e

# Keep in sync with ARG VSCODE_WPILIB_VER in the Dockerfile.
VSCODE_WPILIB_VER="2027.0.0-alpha-8"

# Install the WPILib VS Code extension for GitHub Codespaces.
# WPILib is not on the VS Code marketplace, so customizations.vscode.extensions can't be
# used. postCreateCommand runs before VS Code Server is ready so `code --install-extension`
# fails there. postAttachCommand runs after VS Code has attached, at which point the code
# CLI is live and can register the extension with the running server.
# The Dockerfile handles local devcontainers (VSIX pre-extracted into the image).
if [ "${CODESPACES}" = "true" ] && command -v code >/dev/null 2>&1; then
  if ! code --list-extensions 2>/dev/null | grep -qi "wpilibsuite.vscode-wpilib"; then
    echo "Installing WPILib VS Code extension..."
    wget -q "https://github.com/wpilibsuite/vscode-wpilib/releases/download/v${VSCODE_WPILIB_VER}/vscode-wpilib-${VSCODE_WPILIB_VER}.vsix" -O /tmp/vscode-wpilib.vsix
    code --install-extension /tmp/vscode-wpilib.vsix
    rm /tmp/vscode-wpilib.vsix
  fi
fi
