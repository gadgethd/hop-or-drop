# GitHub build and device checks

The [Android APK workflow](https://github.com/gadgethd/hop-or-drop/actions/workflows/android.yml) tests pushes to main, pull requests into main, manual runs and tag pushes. Use [Releases](https://github.com/gadgethd/hop-or-drop/releases/latest) for public APK downloads. Each workflow job creates a new test signature, so checksums below apply only to their linked artifacts. The two links below identify the exact builds used in these tests on 16–17 December 2026 UTC. GitHub restricts the artifacts to signed-in readers with repository access and retains them for up to 90 days.

| Tested revision | Run and package | SHA-256 of the signed APK |
| --- | --- | --- |
| [258951c](https://github.com/gadgethd/hop-or-drop/commit/258951c0e53bb463a773ef31b80114241722cbae) · first green | [Run 49936867515](https://github.com/gadgethd/hop-or-drop/actions/runs/49936867515) · [artifact](https://github.com/gadgethd/hop-or-drop/actions/runs/49936867515/artifacts/17064715514) | `29d86c09a01fa5f7b45da2a92a57af3163da0491190f4520f8cc981ad36150f5` |
| [f60a94e](https://github.com/gadgethd/hop-or-drop/commit/f60a94e3fbb429292925b48a3a306b6337c96f76) · camera-cutout fixes | [Run 49938224654](https://github.com/gadgethd/hop-or-drop/actions/runs/49938224654) · [artifact](https://github.com/gadgethd/hop-or-drop/actions/runs/49938224654/artifacts/17063792884) | `8e83f89fea6fa54b745c9c16a2dd8f988f44db9ed92078f0229bb2f4c180ed45` |

Each run used Ubuntu 24.04, Temurin 21.0.12+8, Godot 4.8 stable and the matching Android templates. The workflow checks both Godot archive hashes. Android command-line tools 19.0 installed platform 36, build-tools 36.1.0, platform-tools 37.0.3, emulator 37.3.10 and the x86_64 Android 15 Google APIs system image revision 9. The versioned packages are selected in the workflow. The last three numbers describe the tested rolling packages.

Both runs executed the rules, mutation controls, controller and medal checks, then all 6,144 campaign and 3,584 maximum-quota Endless cases before export. The revised controller suite ran 228 checks including the cutout regressions. The test APK had to pass signature, asset, permission, alignment and manifest checks before the [offline smoke test](../../tools/boot_test.py). The test installed the APK on a new 720 × 1280 virtual phone with KVM and software graphics. It checked the title, First Light, Mill Bank and a running wave by screen samples after ordinary taps. The live game survived switching from three-button to gesture navigation. Only then did the job upload the APK.

## Download and inspect

For each artifact I downloaded the named package and checked the three files in it. `REVISION.txt` matched the run's full commit. `sha256sum -c SHA256SUMS` passed. Android reported APK signature schemes v2 and v3, 16 KB alignment, arm64-v8a and x86_64 libraries, minimum API 24, target 36 and no requested permissions. The [APK checker](../../tools/check_apk.py) resolved 12 missions, 36 sounds, both engine notices and all 73 imports. All imported bytes matched the local assets.

I also examined the four native libraries in each download. All 12 loadable segments had 16 KB alignment and compatible file offsets and virtual addresses. The checker now verifies both the ELF architecture and the alignment during export. As a negative control, I changed the first loadable segment's alignment to 4 KB in a memory copy of each library. The checker rejected all eight altered copies. The x86_64 build ran on a 16 KB Android system. The arm64-v8a result is file inspection only.

To repeat with GitHub CLI, substitute the run of interest. Start in the matching checkout, signed into GitHub CLI with repository access. Verify the download before installing.

```bash
run=49938224654
repo=gadgethd/hop-or-drop
sha=$(gh run view "$run" --repo "$repo" --json headSha --jq .headSha)
out="dist/check-$run"
gh run download "$run" --repo "$repo" --name "Hop-or-Drop-Android-test-$sha" --dir "$out"
test "$(cat "$out/REVISION.txt")" = "$sha"
(cd "$out" && sha256sum -c SHA256SUMS)
file="$out/Hop-or-Drop-test.apk"
bt="$ANDROID_HOME/build-tools/36.1.0"
"$bt/apksigner" verify --verbose "$file"
"$bt/zipalign" -c -P 16 4 "$file"
"$bt/aapt2" dump permissions "$file"
python3 tools/check_apk.py "$file"
```

The revised APK and two separate local exports, one from a fresh checkout, had the same 297 payload entries after decompression. Their [content digest](README.md#build-and-reproduction) was `30ee941877c8890809096409d38a2604bd00169ccd58f6e4d758f26f5c1d75e5`. Compression sizes, the ordering of the Godot asset index and three signing records varied. The APK hash in the table checks the precise signed download. A fresh run has its own test key. [Removing a differently signed copy erases its saves](../../README.md#install-the-apk).

## On the installed builds

I removed only the game from each dedicated test emulator before a clean install of a differently signed download. The emulators had airplane mode on and Wi-Fi and data disabled. The tests used the package launcher, touch input and screenshots. No save edits, testing hooks or unlock commands. All play was by AI operators on emulators.

The [first green build](measurements/github-tees.jsonl) cleared Teesside at normal speed in one process. Android's activity start took 922 ms. From Start shift to receipt of the first in-flight screenshot took 4.264 s, including ADB transport. In 245.17 s the three results were 7/7, 16/16 and 23/23 with all 12 urgent letters home. The pilot used five cells and two resends.

### Android 15 · 1080 × 2400 · 4 KB memory pages

The first 1× test of `f60a94e` won the first seven missions. The [festival at Inn](../screenshots/festival.png) is from that pass. The host session ended during Ghost Fleet and the emulator stopped. I discarded the incomplete run for timing and installed the same downloaded file again on a blank game profile.

On the fresh run Android measured **1,421 ms** from activity start to initial display. It took **4.435 s** from the Start shift tap to receipt of a complete screenshot of the first packet in flight. This includes Android input and screen transfers. The operator knew which relay to pick. The game gives the player as much time as needed to read the map.

The [1× touch log](measurements/github-api35.jsonl) covers 1,479.33 seconds from the start of the pilot through the last result. The pilot used 24 guards or filters and 11 resends. It left the speed button alone. All twelve missions ran in the original process without a failed screen transfer, game script error or Android runtime error. [Mission select](../screenshots/github-campaign-tall.png) showed 12 of 12. The [result rows](measurements/results-tall.png), grouped three per region from Teesside down to the Highlands, show **285/289 letters delivered, including 87/87 urgent**. The finale took 158.82 seconds after launch and delivered 33/34 at a mean of 4.32 seconds.

On Coastwatch the player guarded Ridge against the first Cutter, then protected Silos from the weather. Ridge fell to the second Cutter. A resend with the sheltered route connected saved the held letter. The [audio trace](AUDIO.md#a-letter-in-flight) identifies the warning, rescue and final call. All 23 letters and all six urgent calls arrived, with a 3.68-second mean delivery time.

On Last Train the pilot spent three resends in the final outage. At 2:15 a [letter for the hostel was held](../screenshots/cairn-held.png) with five seconds left on the Cutter at Cairn. The pilot resent it. By 2:24 [Cairn was back and all 30 letters were home](../screenshots/hostel-home.png), including all nine urgent.

I then chose Steel & Spray, placed Stacks and Terrace and let the storm and power fault hit without intervention. It failed at 6 of the required 13 deliveries and 2 of 3 urgent. The panel explained that every route needs Terrace. I tapped Retry once. The original empty controls returned within **345.2 ms**, including the input command, an 85 ms wait and transfer of a 10 MB raw frame. Pixel differences were confined to the animated flags at Dock and Shelter. Back showed seed 4998 again. The [digital recording](AUDIO.md#regional-playback) covers placement through defeat.

**Memory and retries.** Android's proportional set size (PSS) rose from 163,655 KiB on the title to 191,310 KiB after all twelve missions. After testing both frame rates below I stayed in the same process and replayed the deliberate loss at 3×. The retry measurement was 306.97 ms. I then ran [40 consecutive build, launch, Back and retry cycles](measurements/github-retries.jsonl) on the same map. Every cycle returned to the original empty controls. PSS went from 203,453 to 203,855 KiB across the 40 cycles, a rise of 402 KiB. The final seven samples spanned 128 KiB. There were no script errors, crashes or process restarts. This short test cannot exclude a slower leak.

### Android 16 · 720 × 1280 · 16 KB memory pages

The [touch log](measurements/github-api36.jsonl) covers a fresh profile on `f60a94e`. Activity Manager reported a 1,920 ms cold launch. Start shift to the first in-flight screenshot took 3.528 s. The pilot tapped the in-game speed button twice after each launch. It used 24 guards or filters and 13 resends. The whole campaign took 613.886 s, staying in the same process. The game remained in the foreground on completion. No script or Android runtime errors appeared for that process.

On Ghost Fleet the pilot [filtered Lifeboat](../screenshots/filtered-compact.png) with two letters home. [Mission select](../screenshots/github-campaign-compact.png) showed all twelve completed. The [final result](../screenshots/github-finale-compact.png) was 33/34 with all 12 urgent home. The Android memory readings ranged from 155,895 to 167,854 KiB proportional set size, starting at 167,854 and ending at 162,237 KiB. A short run can't rule out slower leaks.

The [twelve compact results](measurements/results-compact.png) add up to **282/289 letters and 86/87 urgent**. The sheet contains the score rows cropped from the Android screenshots. Read each region left to right, with Teesside at the top and the Highlands at the bottom.

The two emulators were active together. As the compact test crossed from Blind Beck into Two Valleys, a [20.43-second SurfaceFlinger sample](measurements/compact-busy.json) measured **10.33 FPS**, 35.31 ms median, 303.29 ms p95 and 534.55 ms maximum. The host CPU was nearly saturated during this period. Blind Beck took 74.81 seconds at 3× and delivered 18/21. This was a real slowdown. Both the speed multiplier and the delivery times on the result card refer to simulation time.

### Frame pacing with one emulator running

I shut down the compact Android 16 emulator and measured the tall Android 15 emulator on its own. Both tests used the downloaded `f60a94e` APK at 1× with default sound and motion. I used Stacks, Yards and Terrace on Steel & Spray seed 4998, guarded at 14 and 40 seconds, then resent a held letter after the sample. Both attempts delivered 16/16 letters, 4/4 urgent and all three medals. I used the [SurfaceFlinger tool](../../tools/frame_times.py) with no video or audio recorder running. CPU here is total host utilisation over the sample.

| Target | Frames | Duration | Mean FPS | Median ms | p95 ms | p99 ms | Max ms | Over 50 ms | CPU |
| ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| [60](measurements/github-60.json) | 3,469 | 60.4 s | 57.42 | 16.69 | 22.20 | 33.70 | 80.98 | 2 | 26.34% |
| [30](measurements/github-30.json) | 1,810 | 60.3 s | 30.00 | 33.33 | 34.27 | 35.48 | 51.08 | 1 | 13.46% |

The 60 FPS mode missed its target on average. The 30 FPS mode held its average with occasional late frames. These are short emulator measurements. No claim about a particular phone, battery life or sustained thermal performance follows from them.

I then shut down the tall emulator, restored the compact emulator’s 60 FPS setting and replayed Blind Beck and Two Valleys at 3×. The [same transition sampled in isolation](measurements/compact-solo.json) averaged **45.97 FPS** over 20.73 seconds, with 16.72 ms median, 50.03 ms p95, 116.75 ms maximum and 25.29% host CPU utilisation. Of 954 frames, 52 took over 50 ms. Blind Beck took 38.77 seconds after launch and delivered 21/21, followed by 24/24 on Two Valleys. The compact emulator still missed its 60 FPS target in this test.

### Resume during a warning

After clearing the campaign on the compact emulator, I replayed First Light with Mill Bank. Back opened Pause and one Back press from Settings returned to Pause. I switched on Mute all and Reduced motion, switched off Touch feedback and selected 30 FPS. I then pressed Home during a seven-second power warning at two letters delivered. After 13 seconds out of the app, Android brought the task back to Pause. Opening Pause & plan showed the original countdown.

| Live warning | Returned to planning | Cold launch settings | Cold launch plan |
| :---: | :---: | :---: | :---: |
| <img src="../screenshots/suspend-warning.png" width="172" alt="Seven seconds left with two letters delivered before Home"> | <img src="../screenshots/suspend-restored-warning.png" width="172" alt="Planning with seven seconds left after thirteen seconds at Home"> | <img src="../screenshots/suspend-cold-settings.png" width="172" alt="Muted, reduced motion, touch feedback off and 30 FPS after process restart"> | <img src="../screenshots/suspend-cold-warning.png" width="172" alt="After a new process the same warning and delivery count are restored"> |

I pressed Home again, allowed the background save to finish, force-stopped only the test app and cold-launched it in a different process. The settings screenshot was pixel-identical to the one before Home. Resume shift returned to the same warning and counts. Comparing the two planning screenshots found a difference confined to the moving packet at Mill Bank. The game saves whole simulation ticks. Applying Guard in planning and resuming the shift restored service. All seven letters and both urgent calls arrived, earning all three medals.

### Endless Shift across a restart

Deal 027 opened in the Highlands. The five sites Burn, Path, Mast, Stone and North delivered [34/34 letters and all 12 urgent calls](../screenshots/deal-027-first.png). Next shift carried 4,310 points to Ghost Fleet. I linked Crane, Inn and Beacon, then moved Inn to Church after three deliveries, deliberately cutting the only path to Lookout.

The emulator stopped during the second shift. After restarting it, Resume shift restored the broken route in planning mode with 4,660 points, three letters delivered and Ghost traffic at Crane. I let the shift fail. The result named the missing link to Lookout. **Restart deal** returned to the opening Highlands map with zero points in at most 439.47 ms, including the input command, a 120 ms wait and transfer of the PNG. The returned screenshot and the original starting board matched pixel for pixel.

| Restored route in play | Loss and cause | One tap later | Best after relaunch |
| :---: | :---: | :---: | :---: |
| <img src="../screenshots/deal-027-break.png" width="172" alt="Crane and Beacon separated with the repeater moved to Church"> | <img src="../screenshots/deal-027-loss.png" width="172" alt="Three letters delivered, one urgent, and no link to Lookout"> | <img src="../screenshots/deal-027-retry.png" width="172" alt="Shift one with six kit and zero points in the Highlands"> | <img src="../screenshots/deal-027-best.png" width="172" alt="Deal 027 recalled with 4,660 points and a longest run of one shift"> |

After picking deal 472 I tapped **Best 027**. It recalled Only Our Voices and the record of 4,660 points with one completed shift. I put the app in the background, stopped its process and launched it again. The same best deal and score survived.

On the next play of deal 027 I kept Inn, installed Lifeboat and added a link through Hafod. The first board repeated its original 4,310 points. When the Cutter took Church on the second board, I tapped Resend. [All 28 letters reached Lookout](../screenshots/deal-027-ghost.png). The [touch records](measurements/endless-027.jsonl) use campaign mission numbers to identify the underlying boards.

| Shift | Layout | Mail required | Delivered | Urgent home | Running score |
| ---: | --- | ---: | ---: | ---: | ---: |
| 1 | Only Our Voices | 30 | 34/34 | 12/12 | 4,310 |
| 2 | Ghost Fleet | 23 | 28/28 | 8/8 | 7,815 |
| 3 | Last Train | 24 | 28/30 | 8/9 | 11,265 |
| 4 | [Low Water](../screenshots/deal-027-water.png) | 19 | 23/23 | 7/7 | 14,210 |
| 5 | The Silence | 21 | 25/25 | 8/8 | 17,405 |
| 6 | Gala Night | 25 | 29/30 | 10/10 | 21,100 |
| 7 | [Twin Lights](../screenshots/deal-027-seven.png) | 26 | 28/28 | 8/8 | 24,605 |

These seven shifts ran consecutively in 363.92 seconds on the compact display at 3×, with the 30 FPS setting, mute and reduced motion. The same process stayed in front. The first and last PSS samples were 161,523 and 160,803 KiB. No script or Android runtime errors appeared for this process.

The eighth shift returned to the Highlands with a new weather seed. It required **32** of the 34 letters, up from **30** in shift one. I used Save & exit, sent the app to the background and stopped its process. On a cold launch, the title read Deal 027 and Shift 08. Resume shift returned to [the Highlands at 24,605 points](../screenshots/deal-027-eight.png). The before and after images matched pixel for pixel.

The elapsed clock in the touch log starts again after this cold launch. With the same five sites as shift one, this time I needed a resend. [The eighth result](../screenshots/deal-027-eight-won.png) showed 33/34 letters and 12/12 urgent. The [record screen](../screenshots/deal-027-record.png) recalled deal 027 with **28,825 points and eight completed shifts**.

## What failed during setup

1. [The first job](https://github.com/gadgethd/hop-or-drop/actions/runs/49934584831) could not find `sdkmanager`. The workflow now bootstraps the versioned CLI using a checked archive and calls it by path.
2. [The next run](https://github.com/gadgethd/hop-or-drop/actions/runs/49935213489) installed the SDK. A GUI emulator version probe then needed `libpulse.so.0`. Both the probe and smoke test now use headless mode.
3. [The third attempt](https://github.com/gadgethd/hop-or-drop/actions/runs/49935551667) passed tests and export, but the hosted disk had only 4,855 MB available. The emulator required 7,373 MB. In a local reproduction it changed a requested 2 GiB partition back to 6 GiB. The job now drops downloaded installer archives and, only on a constrained disposable GitHub runner, asks the SDK manager to remove unused NDK packages. The next hosted test had 14 GiB free.
4. An isolated local SDK containing only version 19.0 in a numbered directory failed Godot’s check for `cmdline-tools/latest`. Exposing the same tools at the expected path allowed a fresh checkout to pass the entire suite, export, and boot test. The workflow now adds that alias when needed. The local instructions cover the standard SDK directory and a path without spaces for the AVD manager.

GitHub's authenticated README renderer returned the four expected screenshot elements with descriptions and sizes. I resolved the corresponding files at the tested revision, decoded the images, and compared their bytes and the gameplay video against the local captures.
