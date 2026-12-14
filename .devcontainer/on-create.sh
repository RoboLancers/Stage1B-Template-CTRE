#!/bin/bash
set -e

# Runs as onCreateCommand: once per container, and during Codespaces prebuilds, so
# everything installed here is cached in the prebuild. Must not depend on user secrets.

# WPILib 2027 versions. Keep in sync with GradleRIO in build.gradle, wpilibYear in
# settings.gradle, and the VS Code extension version in Dockerfile / post-attach.sh.
WPILIB_YEAR="2027_alpha7"
WPILIB_VER="2027.0.0-alpha-8"
ADVANTAGESCOPE_VER="v27.0.0-alpha-6"
ELASTIC_VER="v2027.0.0-alpha10"

# WPILib 2027 home on Linux is $XDG_DATA_HOME/wpilib/<year> (default ~/.local/share/wpilib/<year>).
# GradleRIO (WPIExtension.computeHomeRoot), settings.gradle and the vscode-wpilib extension
# all resolve it this way, so we mirror that logic exactly.
if [ -n "$XDG_DATA_HOME" ] && [[ "$XDG_DATA_HOME" = /* ]]; then
  WPILIB_HOME="$XDG_DATA_HOME/wpilib/$WPILIB_YEAR"
else
  WPILIB_HOME="$HOME/.local/share/wpilib/$WPILIB_YEAR"
fi
echo "Using WPILib home: $WPILIB_HOME"

# Locate the JDK (Java 25, from the devcontainer Java feature): prefer $JAVA_HOME,
# fall back to resolving the java binary.
if [ -n "$JAVA_HOME" ] && [ -d "$JAVA_HOME" ]; then
  WPILIB_JDK="$JAVA_HOME"
else
  WPILIB_JDK=$(readlink -f "$(which java)" | sed 's|/bin/java$||')
fi
echo "Using JDK at: $WPILIB_JDK"

# Create the WPILib home structure the vscode-wpilib extension and GradleRIO expect.
# The extension looks for <home>/jdk/ to configure java.jdt.ls.java.home.
mkdir -p "$WPILIB_HOME"
ln -sfn "$WPILIB_JDK" "$WPILIB_HOME/jdk"
mkdir -p "$WPILIB_HOME/maven"       # settings.gradle pluginManagement repo
mkdir -p "$WPILIB_HOME/vendordeps"  # vendordep plugin looks here for offline vendordeps

# Install WPILib tools directly from frcmaven.
# In 2027 the Java tools (SmartDashboard, Shuffleboard, PathWeaver, RobotBuilder) and the
# processstarter launcher are gone; only native C++ tools remain, under org.wpilib.tools.
# Layout notes:
#  - The vscode-wpilib extension reads tools/tools.json and on Linux launches
#    tools/<name lowercased> (e.g. tools/glass).
#  - GradleRIO's CppToolRunTask (./gradlew Glass) runs tools/<Name> (e.g. tools/Glass).
# So we install the lowercase binary and add a PascalCase symlink for GradleRIO.
TOOLS_DIR="$WPILIB_HOME/tools"
mkdir -p "$TOOLS_DIR"
FRCMAVEN="https://frcmaven.wpi.edu/artifactory/release/org/wpilib/tools"

echo "Installing native tools..."
for TOOL in OutlineViewer Glass SysId DataLogTool wpical; do
  BIN="${TOOL,,}"
  wget -q "$FRCMAVEN/$TOOL/$WPILIB_VER/$TOOL-$WPILIB_VER-linuxx86-64.zip" -O "/tmp/$TOOL.zip"
  unzip -p "/tmp/$TOOL.zip" "linux/x86-64/$BIN" > "$TOOLS_DIR/$BIN"
  chmod +x "$TOOLS_DIR/$BIN"
  [ "$TOOL" != "$BIN" ] && ln -sfn "$BIN" "$TOOLS_DIR/$TOOL"
  rm "/tmp/$TOOL.zip"
done

# AdvantageScope and Elastic are not frcmaven artifacts — the WPILib installer bundles
# them from GitHub releases into <home>/<app>/. We add lowercase launcher scripts in tools/
# so the extension's "Start Tool" menu can find them.

echo "Installing AdvantageScope..."
rm -rf "$WPILIB_HOME/advantagescope"
mkdir -p "$WPILIB_HOME/advantagescope"
wget -q "https://github.com/Mechanical-Advantage/AdvantageScope/releases/download/$ADVANTAGESCOPE_VER/advantagescope-wpilib-linux-x64.zip" -O /tmp/advantagescope.zip
unzip -q /tmp/advantagescope.zip -d "$WPILIB_HOME/advantagescope"
chmod +x "$WPILIB_HOME/advantagescope/advantagescope-wpilib"
# Electron apps need --no-sandbox in containers (no user namespace sandbox support)
cat > "$TOOLS_DIR/advantagescope" << LAUNCHER
#!/bin/bash
exec "$WPILIB_HOME/advantagescope/advantagescope-wpilib" --no-sandbox "\$@"
LAUNCHER
chmod +x "$TOOLS_DIR/advantagescope"
rm /tmp/advantagescope.zip

# Point AdvantageScope's custom assets folder at advantagescope-assets/ in this repo, so
# custom fields/robots/joysticks are version-controlled with the robot code. Each asset
# goes in its own subfolder named TYPE_NAME, e.g. advantagescope-assets/Field2d_PracticeField/
# containing config.json + image. (Same as AdvantageScope > Use Custom Assets Folder.)
# This script runs from the workspace root (/workspaces/<repo> in Codespaces).
ASSETS_DIR="$PWD/advantagescope-assets"
mkdir -p "$ASSETS_DIR"
mkdir -p ~/.config/AdvantageScope
python3 - "$ASSETS_DIR" << 'PYEOF'
import json, os, sys
path = os.path.expanduser("~/.config/AdvantageScope/prefs.json")
prefs = {}
if os.path.exists(path):
    with open(path) as f:
        prefs = json.load(f)
prefs["userAssetsFolder"] = sys.argv[1]
with open(path, "w") as f:
    json.dump(prefs, f)
PYEOF

echo "Installing Elastic..."
rm -rf "$WPILIB_HOME/elastic"
mkdir -p "$WPILIB_HOME/elastic"
wget -q "https://github.com/Gold872/elastic_dashboard/releases/download/$ELASTIC_VER/Elastic-WPILib-Linux.zip" -O /tmp/elastic.zip
unzip -q /tmp/elastic.zip -d "$WPILIB_HOME/elastic"
chmod +x "$WPILIB_HOME/elastic/elastic_dashboard"
cat > "$TOOLS_DIR/elastic" << LAUNCHER
#!/bin/bash
exec "$WPILIB_HOME/elastic/elastic_dashboard" "\$@"
LAUNCHER
chmod +x "$TOOLS_DIR/elastic"
rm /tmp/elastic.zip

# tools.json in the same format the 2027 WPILib installer writes. The vscode-wpilib
# extension registers one "Start Tool" entry per element whose launcher exists.
cpp_tool() {
  printf '  {"name": "%s", "version": "%s", "artifact": {"classifier": "linuxx86-64", "extension": "zip", "groupId": "org.wpilib.tools", "version": "%s", "artifactId": "%s"}, "cpp": true},\n' \
    "$1" "$WPILIB_VER" "$WPILIB_VER" "$1"
}
{
  echo "["
  for TOOL in OutlineViewer Glass SysId DataLogTool wpical; do cpp_tool "$TOOL"; done
  echo "  {\"name\": \"AdvantageScope\", \"version\": \"$ADVANTAGESCOPE_VER\"},"
  echo "  {\"name\": \"Elastic\", \"version\": \"$ELASTIC_VER\"}"
  echo "]"
} > "$TOOLS_DIR/tools.json"

echo "WPILib tools installed to $TOOLS_DIR"

echo "WPILib devcontainer setup complete"
