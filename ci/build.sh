# ci/build.sh VERSION OUT [test] : signed APK; "test" makes an emulator build that runs the crash test by itself
V=$1; OUT=$(realpath -m $2); R=$(cd "$(dirname "$0")/.." && pwd); W=$(mktemp -d); cp -r ${4:-$R/game} $W/game; cp $R/game/tools/crash.gd $W/game/tools/; cd $W/game
if [ "$3" = test ]; then
 sed -i 's/exclude_filter=.*/exclude_filter=""/; s/arm64-v8a=true/arm64-v8a=false/; s/x86_64=false/x86_64=true/; s/com.asd.lta/com.asd.ltatest/' export_presets.cfg
 sed -i 's#renderer/rendering_method="mobile"#renderer/rendering_method="gl_compatibility"\nrenderer/rendering_method.mobile="gl_compatibility"#' project.godot # the simulated phone cannot show Vulkan
 sed -i 's#if "--test" in OS.get_cmdline_user_args(): add_child(load("res://tools/autotest.gd").new())#add_child(load("res://tools/crash.gd").new())#' scripts/main.gd; grep -c crash.gd scripts/main.gd
fi
export GODOT_ANDROID_KEYSTORE_RELEASE_PATH="${GODOT_ANDROID_KEYSTORE_RELEASE_PATH:-$R/signing/lta-debug.keystore}" GODOT_ANDROID_KEYSTORE_RELEASE_USER="${GODOT_ANDROID_KEYSTORE_RELEASE_USER:-androiddebugkey}" GODOT_ANDROID_KEYSTORE_RELEASE_PASSWORD="${GODOT_ANDROID_KEYSTORE_RELEASE_PASSWORD:-android}"
mkdir -p $(dirname $OUT); ~/g/$V/godot --headless --import 2>&1 | grep -E "ERROR" | head; ~/g/$V/godot --headless --export-release Android $OUT 2>&1 | grep -E "ERROR|WARN" | head -20; ls -la $OUT
