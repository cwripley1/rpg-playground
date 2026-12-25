#!/usr/bin/env bash
# Builds the signed release app at build/RpgPlayground.apk.
# Needs VERSION_CODE, ANDROID_HOME, JAVA_HOME, KEYSTORE_FILE and KEYSTORE_PASSWORD.
set -euo pipefail
cd "$(dirname "$0")/.."

# Godot reads the SDK paths from its editor settings.
mkdir -p "$HOME/.config/godot"
cat > "$HOME/.config/godot/editor_settings-4.8.tres" <<EOF
[gd_resource type="EditorSettings" format=3]

[resource]
export/android/java_sdk_path = "$JAVA_HOME"
export/android/android_sdk_path = "$ANDROID_HOME"
EOF

# Android only installs an update whose version code is higher than the last one.
sed -i -e "s|^version/code=.*|version/code=$VERSION_CODE|" \
  -e "s|^version/name=.*|version/name=\"1.0.$VERSION_CODE\"|" export_presets.cfg
# The game reads this to compare itself with the newest release (updates/updates.gd).
sed -i "s|^config/version=.*|config/version=\"1.0.$VERSION_CODE\"|" project.godot
grep -q "^config/version=\"1.0.$VERSION_CODE\"" project.godot

export GODOT_ANDROID_KEYSTORE_RELEASE_PATH="$KEYSTORE_FILE"
export GODOT_ANDROID_KEYSTORE_RELEASE_USER=rpgplayground
export GODOT_ANDROID_KEYSTORE_RELEASE_PASSWORD="$KEYSTORE_PASSWORD"

mkdir -p build
"$HOME/godot/godot" --headless --path . --import
"$HOME/godot/godot" --headless --path . --export-release Android build/RpgPlayground.apk
"$ANDROID_HOME/build-tools/36.1.0/apksigner" verify build/RpgPlayground.apk
# The 2.5D view builds the world from the map text at runtime, so it has to be inside the app.
unzip -l build/RpgPlayground.apk | grep -q "map_layout.txt" || { echo "::error::world/map_layout.txt is missing from the APK."; exit 1; }
# Play Protect blocks this game as harmful when it can install apps, so make sure it can't.
permissions=$("$ANDROID_HOME/build-tools/36.1.0/aapt2" dump permissions build/RpgPlayground.apk)
if grep -q "android.permission.REQUEST_INSTALL_PACKAGES" <<< "$permissions"; then
  echo "::error::The APK asks to install apps, which Play Protect blocks."
  exit 1
fi
