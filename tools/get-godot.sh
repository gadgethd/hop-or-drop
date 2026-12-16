#!/usr/bin/env bash
# Linux x86-64. Install in this checkout only. No editor, SDK or shell profile changes.
set -euo pipefail
cd "$(dirname "$0")/.."
destination="$PWD/.work/godot-4.8"
mkdir -p "$destination"/{cache,config,downloads,bin,data/godot/export_templates/4.8.stable}
cd "$destination"
release=https://github.com/godotengine/godot/releases/download/4.8-stable
editor=Godot_v4.8-stable_linux.x86_64
archive=Godot_v4.8-stable_export_templates.tpz
get_asset() {
    local filename="$1" hash="$2" target="downloads/$1"
    if [[ ! -s "$target" ]]; then
        curl -fsSL --retry 4 --retry-all-errors --connect-timeout 35 \
            "$release/$filename" -o "$target.partial"
        mv "$target.partial" "$target"
    fi
    echo "$hash  $target" | sha256sum --check
}
get_asset "$editor.zip" df6cc1aa1dab73ae61bfe9607a4cbcd8e9d8312f1c2792bc7234c2c3bb3b8893
get_asset "$archive" b8469c093e25fab3b78c8e3e12474cd962550116ba363eac7bb83adc9c730c78
unzip -qjo "downloads/$editor.zip" "$editor" -d bin
mv -f "bin/$editor" bin/godot
chmod +x bin/godot
unzip -qjo "downloads/$archive" templates/android_debug.apk templates/android_release.apk \
    templates/version.txt -d data/godot/export_templates/4.8.stable
cat >env.sh <<'ENV'
hop_tools="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
export GODOT="$hop_tools/bin/godot"
export XDG_CONFIG_HOME="$hop_tools/config"
export XDG_CACHE_HOME="$hop_tools/cache"
export XDG_DATA_HOME="$hop_tools/data"
export PATH="$hop_tools/bin:$PATH"
unset hop_tools
ENV
source env.sh
[[ "$(godot --version)" == 4.8.stable.official.6b1d9928d ]]
echo 'Ready. Run source .work/godot-4.8/env.sh in the build shell.'
