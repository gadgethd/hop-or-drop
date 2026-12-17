# Hop or Drop

Britain’s power grid is down. You’re the volunteer on the night shift. Put a repeater on a roof, watch a letter hop across the estuary, then decide whether to spend your last cell on the ridge or risk a slower route home.

**An offline portrait game for Android** · 12 missions · 4 UK regions · 512 Endless Shift deals

| First light | A flood in Teesside | The Blackout targets Ridge | Signal home |
| :---: | :---: | :---: | :---: |
| <img src="docs/screenshots/title.png" width="202" alt="The radio tower and lighthouse at sunset on the Android title screen"> | <img src="docs/screenshots/coastwatch.png" width="202" alt="The same mint letter fans out over three links on Coastwatch"> | <img src="docs/screenshots/cutter.png" width="202" alt="A Cutter locks on to the exposed relay and Guard lights up"> | <img src="docs/screenshots/result.png" width="202" alt="Coastwatch saved with all 23 letters and all six urgent calls delivered"> |

[Watch Coastwatch with game audio · 38 seconds](docs/gameplay.mp4) · [Download the APK](https://github.com/gadgethd/hop-or-drop/releases/latest/download/Hop-or-Drop-test.apk) · [See how the downloads played](docs/qa/HOSTED.md)

## Play a shift

1. Tap **Start shift**, tap **+** at **Mill Bank**, then **Launch**. The first letter is already moving. For a second go, try the slower Jetty route or get every letter home using just one relay.
2. Connect your station to the flags. Hold a site to survey it. Tap to build, tap a mast and a new site to move it, or tap the mast twice to lift it before launch. **Undo** is free while building. Pinch to zoom, drag to pan and tap **Fit** to pull back.
3. Watch the shapes. Mint envelopes carry mail. Gold diamonds are urgent and jump queues. A flood can fan out through several repeaters. The first copy home teaches later letters a direct path. Dotted links take longer and a cross marks blocked ground.
4. When a site is marked, **Guard** it with a cell or spend a move to make a detour. **Filter** lets ordinary mail through a congested relay. **Resend** sends a held letter out as a new flood. Check that the backup is live first. To save a particular mast, tap it while it’s marked.
5. Reach the mail and urgent targets, deliver to every flag and bring home any compulsory call. Each win opens the next mission. Fast route, Reliable and Thrifty medals accumulate across replays. Try **Retry** for the same weather or **New seed** to change it.

**Try mission 03, Coastwatch, at 1×.** The ridge is quick. The cottages take an extra relay. The last gold call has to reach the rescue crew even if both counters are already ticked. Listen for the call sign.

**Back** opens Pause on a live map. **Pause & plan** lets you move relays and respond with the clocks stopped. **Save & exit** keeps one current shift on this device. The title resumes it. Starting a different shift replaces that slot. Settings include 30 or 60 FPS, reduced motion, touch feedback, three sound controls, mute and a sound check. Speed cycles through 1×, 2× and 3×.

| Region | What changes |
| --- | --- |
| [Teesside](docs/screenshots/steel-resend.png) | Industrial rooftops, a fast squall and the Cutter’s first visit |
| [Pennines](docs/screenshots/beck.png) | Two-kit peaks, blocked valleys and the extra load of a festival |
| [Welsh coast](docs/screenshots/ghost.png) | Tidal crossings, harbour lights and Ghost traffic |
| [Highlands](docs/screenshots/push.png) | Sparse links, volunteers, three destinations and two successive Blackout pushes |

**Endless Shift** is on the Missions screen. Choose a deal from 000–511, shuffle or replay your best. Carry points across the later maps as delivery quotas rise. A missed shift ends the run. Records, settings and progress stay local.

## Install the APK

**[Download the latest APK](https://github.com/gadgethd/hop-or-drop/releases/latest/download/Hop-or-Drop-test.apk)** and open it on Android. No GitHub account is required. The [release page](https://github.com/gadgethd/hop-or-drop/releases/latest) also has `REVISION.txt` and `SHA256SUMS`. To check the download and install with ADB, put all three files in one folder and run the following commands.

```bash
cat REVISION.txt
sha256sum -c SHA256SUMS
adb -s "$ANDROID_SERIAL" install Hop-or-Drop-test.apk
```

The package is `io.github.gadgethd.hopordrop`. It uses Godot’s native Android release template, OpenGL ES 3 and a **test signature**. It includes arm64-v8a and x86_64, targets API 36 and declares API 24 as its minimum. Tested on Android 15 and 16 emulators at 1080 × 2400 and 720 × 1280, including a 16 KB page-size image. No physical handset was tested.

**Installing a new test build can erase progress.** A clean checkout or new Actions run creates a new signing key. Android will reject an in-place update signed by another key. Removing the old app to install the new build also removes its local save. Builds from the same local checkout reuse the key under ignored `build/sign-test/` until removed. No production key, account, ads, analytics, backend, network or radio permissions. There is no store release.

## Build from source

For Linux x86-64, use Git, Bash, curl, unzip, OpenSSL, Python 3.10+ and a JDK with `keytool`. The tested JDK is Temurin 21.0.12+8. Point `JAVA_HOME` and `ANDROID_HOME` at the JDK and an Android SDK, with `sdkmanager` on PATH and the relevant SDK licences accepted. Godot also checks for the standard `cmdline-tools/latest` directory, even with the versioned package installed. Run from the repository root.

```bash
# Android Studio normally provides this directory. Standalone SDKs may need it.
if [ ! -x "$ANDROID_HOME/cmdline-tools/latest/bin/sdkmanager" ]; then
  sdkmanager --install "cmdline-tools;latest"
fi
sdkmanager --install "cmdline-tools;19.0" "platforms;android-36" \
  "build-tools;36.1.0" "platform-tools"
tools/get-godot.sh
source .work/godot-4.8/env.sh
DEALS=512 tools/assemble.sh
(cd dist && sha256sum -c SHA256SUMS)
```

[The bootstrap](tools/get-godot.sh) verifies SHA-256 for the [Godot 4.8 stable](https://github.com/godotengine/godot/releases/tag/4.8-stable) editor and templates. The build imports the committed assets, tests the simulator, rejects five deliberately broken implementations, exercises the controller, checks medals and sweeps the deals before export. Omit `DEALS=512` for a 12-deal development pass. The final steps align, sign and verify `dist/Hop-or-Drop-test.apk`, reject requested permissions, and compare every imported asset against the APK. Signing and archive metadata can vary across builds.

For a disposable offline install and launch test with KVM, also install the emulator and API 35 image. Keep the Android SDK itself in a path without spaces for the command-line AVD manager. Leave at least 8 GiB free after installing the image. The emulator reserves 6 GiB plus headroom for its data partition.

```bash
sdkmanager --install "emulator" "system-images;android-35;google_apis;x86_64"
tools/smoke.sh
```

## Publish a GitHub Release

The [workflow](.github/workflows/android.yml) builds on main pushes, pull requests into main, manual runs and tag pushes. Every pushed tag on a commit containing this workflow triggers a public release after the build and offline emulator tests pass. Only the tag publishing job has write access. It uses the tested APK and publishes the checksum and revision alongside it. Reruns leave existing releases untouched.

Before tagging, update `version/name` and increment `version/code` in [the Android preset](game/export_presets.cfg), then commit the change. For example, to release version 1.0.1 from that commit, run

```bash
git tag v1.0.1
git push origin v1.0.1
```

Use the [Actions artifacts](https://github.com/gadgethd/hop-or-drop/actions/workflows/android.yml) for untagged builds while signed in to GitHub. The Android SDK distributes emulator and platform-tools updates on rolling channels. The [test notes](docs/qa/README.md) record the local versions and scope of verification.

## Inside the game

- [MeshCore research](docs/MESHCORE-RESEARCH.md) traces flood and direct packets against a pinned upstream revision. This independent game uses fictional traffic, weather, sites and terrain.
- [Region packs](docs/PACKS.md) and a [sample configuration](docs/sample-region.json) explain the mission data, terrain rules, event budgets and seeded deals.
- [Art, audio and licences](docs/ASSETS.md) cover the editable Blender scenes, headless bakes, synthesis, fonts and engine notices. Runtime assets are ordinary Git files. Normal builds need neither Blender nor Git LFS.
- [Campaign, device and performance tests](docs/qa/README.md), [blind playtest](docs/qa/INDEPENDENT.md) and [Android audio checks](docs/qa/AUDIO.md) cover failures and replays.
