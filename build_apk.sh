#!/bin/sh
# Rebuild the APK. Needs Godot 4.6.3 with its Android export templates, a JDK and Android build-tools set in the Godot editor settings.
cd "$(dirname "$0")/game" || exit 1
export GODOT_ANDROID_KEYSTORE_RELEASE_PATH="${GODOT_ANDROID_KEYSTORE_RELEASE_PATH:-$(cd ../signing && pwd)/lta-debug.keystore}"
export GODOT_ANDROID_KEYSTORE_RELEASE_USER="${GODOT_ANDROID_KEYSTORE_RELEASE_USER:-androiddebugkey}"
export GODOT_ANDROID_KEYSTORE_RELEASE_PASSWORD="${GODOT_ANDROID_KEYSTORE_RELEASE_PASSWORD:-android}"
mkdir -p ../dist && ${GODOT:-godot} --headless --import >/dev/null 2>&1; ${GODOT:-godot} --headless --export-release Android ../dist/LTA.apk
