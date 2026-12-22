# ci/setup.sh VERSION : Godot plus Android export templates and signing tools
V=$1; B=https://github.com/godotengine/godot/releases/download/$V-stable
mkdir -p ~/g/$V && cd ~/g/$V && curl -sSL -o g.zip $B/Godot_v$V-stable_linux.x86_64.zip && unzip -oq g.zip && mv Godot_v* godot && curl -sSL -o t.tpz $B/Godot_v$V-stable_export_templates.tpz
T=~/.local/share/godot/export_templates/$V.stable; mkdir -p $T && unzip -oqj t.tpz templates/android_release.apk templates/android_debug.apk templates/version.txt -d $T && rm t.tpz g.zip
mkdir -p ~/.config/godot; BT=$(ls -d $ANDROID_HOME/build-tools/* | tail -1); echo "build tools $BT"
printf '[gd_resource type="EditorSettings" format=3]\n\n[resource]\nexport/android/java_sdk_path = "%s"\nexport/android/android_sdk_path = "%s"\n' "$JAVA_HOME" "$ANDROID_HOME" > ~/.config/godot/editor_settings-${V%.*}.tres
