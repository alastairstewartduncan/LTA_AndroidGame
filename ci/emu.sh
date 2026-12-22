mkdir -p shots; adb shell settings put global hide_error_dialogs 1; adb shell settings put secure immersive_mode_confirmations confirmed; sleep 120; adb logcat -G 16M
for f in $(ls test-*.apk); do n=${f%.apk}; adb uninstall com.asd.ltatest >/dev/null 2>&1; adb install $f; adb logcat -c; adb shell monkey -p com.asd.ltatest 1 >/dev/null 2>&1
 for i in $(seq 1 60); do sleep 15; p=$(adb shell pidof com.asd.ltatest); [ $((i%8)) = 0 ] && adb exec-out screencap -p > shots/$n-$i.png; [ -z "$p" ] && { echo "$n: PROCESS GONE at $((i*15))s"; break; }; adb logcat -d -s godot | grep -q SURVIVED && break; done
 adb logcat -d > shots/$n.log; adb logcat -d -b crash > shots/$n.crash; echo "== $n"; grep -E " R[0-9]+ |SURVIVED|ALL DONE|LOOPS PAST|Vulkan|OpenGL API" shots/$n.log | tail -12; tail -40 shots/$n.crash; adb shell am force-stop com.asd.ltatest; gzip -f shots/$n.log; done
exit 0
