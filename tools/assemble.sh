#!/usr/bin/env bash
# Compile the Godot release template with short-lived test signing.
set -euo pipefail
cd "$(dirname "$0")/.."
root="$PWD"
: "${ANDROID_HOME:?Set ANDROID_HOME to an Android SDK with build-tools 36.1.0}"
: "${JAVA_HOME:?Set JAVA_HOME to JDK 21}"
export PATH="$JAVA_HOME/bin:$ANDROID_HOME/platform-tools:$PATH"
export ANDROID_SDK_ROOT="$ANDROID_HOME"
bt="$ANDROID_HOME/build-tools/36.1.0"
engine="${GODOT:-godot}"
[[ "$("$engine" --version)" == 4.8.stable.* ]] || { echo "Expected Godot 4.8 stable"; exit 1; }
# Keep generated files, Android editor settings and signing material out of game/.
mkdir -p build dist
umask 077
run_step() {
  local label="$1"
  shift
  "$engine" --headless --path game "$@" 2>&1 | tee "build/$label.log"
  if grep -qE 'SCRIPT ERROR:|^ERROR:' "build/$label.log"; then exit 1; fi
}
run_step import --import
run_step rules --script tests/run.gd
grep -q 'SIM .*0 failures' build/rules.log
python3 tools/mutate.py | tee build/mutations.log
run_step interaction --script tests/interaction.gd
grep -q 'INTERACTION .*0 failures' build/interaction.log
run_step medals --script tests/medals.gd
grep -q 'MEDALS failures 0' build/medals.log
run_step campaign --script tests/sweep.gd -- "${DEALS:-12}"
grep -q 'SWEEP failures 0' build/campaign.log
run_step endless --script tests/sweep.gd -- "${DEALS:-12}" endless
grep -q 'SWEEP failures 0' build/endless.log
run_step export --export-release Android "$root/build/unsigned.apk"
# Declare support for runtime resource overlay changes and finish the icon map.
python3 tools/prepare_android.py build/unsigned.apk build/prepared.apk
"$bt/zipalign" -P 16 -f 4 build/prepared.apk build/aligned.apk
# Test-only. Each clean checkout or hosted job gets a distinct identity.
keys="$root/build/sign-test"
mkdir -p "$keys"
if [[ ! -f "$keys/test.p12" ]]; then
  openssl rand -hex 24 > "$keys/password"
  keytool -genkeypair -keystore "$keys/test.p12" -storetype PKCS12 \
    -storepass:file "$keys/password" -keypass:file "$keys/password" \
    -alias hop-test -keyalg RSA -keysize 2048 -validity 3650 \
    -dname "CN=Hop or Drop Android Test" -noprompt
fi
name=Hop-or-Drop-test.apk
"$bt/apksigner" sign --ks "$keys/test.p12" --ks-key-alias hop-test \
  --ks-pass "file:$keys/password" \
  --v4-signing-enabled false --out "dist/$name" build/aligned.apk
"$bt/apksigner" verify --verbose "dist/$name"
"$bt/zipalign" -c -P 16 4 "dist/$name"
"$bt/aapt2" dump permissions "dist/$name" | tee build/permissions.txt
if grep -q 'uses-permission' build/permissions.txt; then echo "Unexpected Android permission"; exit 1; fi
"$bt/aapt2" dump badging "dist/$name" > build/badging.txt
"$bt/aapt2" dump xmltree --file AndroidManifest.xml "dist/$name" > build/manifest.txt
grep -qi 'configChanges(0x0101001f)=0xd0003ff4' build/manifest.txt
grep -q "package: name='io.github.gadgethd.hopordrop'" build/badging.txt
grep -q "arm64-v8a" build/badging.txt
grep -q "x86_64" build/badging.txt
python3 tools/check_apk.py "dist/$name" --match-imports
git rev-parse --verify HEAD >dist/REVISION.txt 2>/dev/null || echo 'local working tree' >dist/REVISION.txt
if ! git diff --quiet HEAD -- game tools 2>/dev/null; then echo 'with local modifications' >>dist/REVISION.txt; fi
(cd dist && sha256sum "$name" >SHA256SUMS && sha256sum -c SHA256SUMS)
