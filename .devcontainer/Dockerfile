FROM mcr.microsoft.com/devcontainers/base:ubuntu-24.04

# Keep in sync with GradleRIO in build.gradle and VSCODE_WPILIB_VER in post-attach.sh.
ARG VSCODE_WPILIB_VER=2027.0.0-alpha-8

# System dependencies for WPILib simulation and the native tools (Glass, SysId, ...).
# Done here rather than in a lifecycle script so it is cached in the image layer.
# Codespaces have no GPU: libgl1-mesa-dri provides llvmpipe software OpenGL for the
# sim GUI / Glass when rendered on the desktop-lite (noVNC) display.
RUN apt-get update && export DEBIAN_FRONTEND=noninteractive \
 && apt-get install -y --no-install-recommends \
    build-essential \
    cmake \
    pkg-config \
    libgl1 \
    libgl1-mesa-dri \
    libegl1 \
    libgl-dev \
    libxrender1 \
    libxrandr2 \
    libxinerama1 \
    libxcursor1 \
    libxi6 \
    libxext6 \
    libx11-dev \
    xauth \
    x11-apps \
    wget \
    unzip \
 && rm -rf /var/lib/apt/lists/*

# Pre-install the WPILib VS Code extension at image-build time so it exists before the
# VS Code server scans its extensions folder. The marketplace version is blocked
# ("use WPILib Installer"), so we use the VSIX directly.
#  - ~/.vscode-server/extensions  : local Dev Containers
#  - ~/.vscode-remote/extensions  : GitHub Codespaces
# post-attach.sh is the fallback that registers it through the `code` CLI if needed.
RUN wget -q "https://github.com/wpilibsuite/vscode-wpilib/releases/download/v${VSCODE_WPILIB_VER}/vscode-wpilib-${VSCODE_WPILIB_VER}.vsix" -O /tmp/vscode-wpilib.vsix \
 && unzip -q /tmp/vscode-wpilib.vsix 'extension/*' -d /tmp/vscode-wpilib-unpack \
 && for SERVER_DIR in .vscode-server .vscode-remote; do \
      EXT_DIR="/home/vscode/$SERVER_DIR/extensions/wpilibsuite.vscode-wpilib-${VSCODE_WPILIB_VER}"; \
      mkdir -p "$EXT_DIR" && cp -r /tmp/vscode-wpilib-unpack/extension/. "$EXT_DIR/"; \
    done \
 && chown -R vscode:vscode /home/vscode/.vscode-server /home/vscode/.vscode-remote \
 && rm -rf /tmp/vscode-wpilib-unpack /tmp/vscode-wpilib.vsix
