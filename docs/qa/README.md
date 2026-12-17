# How Hop or Drop was tested

We played local APKs and packages downloaded from GitHub Actions. All gameplay captures came from the installed Android app. [Hosted builds and download checks](HOSTED.md) record the revisions separately. Tests used emulators and AI operators. There was no human playtest or physical handset. [Independent tester’s report](INDEPENDENT.md) · [Sound evidence](AUDIO.md) · [Release checklist](CHECKLIST.md)

## Rules and coverage

A clean clone was imported with Godot 4.8 stable, revision `6b1d9928d`, before testing and export. The simulation advances in 100 ms steps. It does not use render frames, wall time or the audio random stream.

| Run | Result |
| --- | --- |
| [Known answers and pack validation](../../game/tests/run.gd) | 2,234 checks passed. One and many hops, fan-out and merging, direct paths, relay limits, congestion, urgent order, terrain, downed sites, score thresholds, hazard timing, identical retries, save corruption, and the example terrain pack. |
| [Mutation controls](../../tools/mutate.py) | The control passed. All five separately broken versions failed the intended assertion. Changes disabled duplicate suppression, passed a terrain barrier, broke the repeater cap, removed the priority threshold or made a filter free. |
| [Controller and mixer](../../game/tests/interaction.gd) | 228 checks passed. The original 66 cover touch, zoom, long press, Back, exact pause and restore, buses, replays and the last call clearing Ridge. Another 156 check the guide and credits at four heights. Six check usable display bounds and the title crop. |
| [Default-board enumeration](../../game/tests/medals.gd) | 242 affordable launchable builds. 166 won under at least one tested policy, including 80 that won without further input. At least two winning builds on every board. Each medal was earned on every board across attempts. |
| [Campaign sweep](../../game/tests/sweep.gd) | 12 × 512 = **6,144** board/deal pairs. A legal win for every pair. |
| [Endless sweep](../../game/tests/sweep.gd) | 7 × 512 = **3,584** pairs at maximum quota. A legal win for every pair. |

The [route policies](../../game/tests/plans.gd) place within budget and act every seventh tick using announced incidents, learned routes and current letters. They try routes in sequence, stopping at the first win for each deal. The sweep checks the risk budget, warning lead of at least seven seconds, no hit before 14 seconds and a bounded number of flights. The default-seed passes also compare an unattended plan. The tests establish that a solution exists. They do not certify every possible placement, human reaction time or hardware combination.

**Regression cases.** Early runs lost urgent classifications when JSON numbers and integer dispatch IDs were compared. The loader now normalises the IDs. Ghost Fleet seed **212922** initially defeated the route list. The four-site ABCD plan still loses, while adding E saves all 28. Both outcomes are assertions. This was a gap in the tested routes. The seed remains available.

For the first winning policy we compared ten times the number of drops plus spent cells and redirects. First Light had the same cost on all deals, intentionally. In Coastwatch it ranged from 1 on seed 212922 to 55 on 54211. Only Our Voices ranged from 3 on 104534 to 17 on 305826. These values helped choose easy and harsh replays. In the redesigned Twin Lights, the two flags, tidal bar and longer inland route make the choice of starting sites consequential. Only 10 of its 39 launchable layouts won with the three simple policies.

## Android play

The primary test phone was a dedicated x86_64 Android 15 emulator, API 35, 1080 × 2400 at 420 dpi, 4 KB pages. Other runs used 720 × 1280 at 320 dpi on API 35 with software graphics, plus Android 16 API 36 with 16 KB pages. Local tools included emulator 37.1.11 on API 35 and 37.3.10 on API 36, platform-tools 37.0.1, build-tools 36.1.0, SDK 36 and Temurin 21.0.12+8 on Linux. Airplane mode was on, Wi-Fi and data were disabled and the APK requested no Android permissions.

Android input, normal launches, screen captures, app-specific process diagnostics and digital audio were used for acceptance. No edited profile, skip-level option, input into the game process, network connection or test code in the APK. A separate [blind playtest](INDEPENDENT.md) included nine finished attempts and follow-up on replacement builds.

### A complete run from a clean profile

These two local runs were made before the additional camera-cutout tests. The updated game subsequently went through the [hosted build and device checks](HOSTED.md).

The table records a continuous [1080 × 2400 playthrough](measurements/campaign-api35.jsonl), including navigation, placement and result screens. The pilot used the normal speed button after launch and responded to visible controls. The board IDs refer to the [mission data](../../game/campaign). Mail includes urgent letters. Time is mean delivery time in game seconds.

| # | Mission | Built | Kit budget | Mail | Urgent | Time |
| ---: | --- | --- | ---: | ---: | ---: | ---: |
| 01 | First Light | A | 2 | 7/7 | 2/2 | 2.18 |
| 02 | Steel & Spray | ABC | 4 | 16/16 | 4/4 | 3.94 |
| 03 | Coastwatch | ABCDE | 5 | 23/23 | 6/6 | 3.73 |
| 04 | Blind Beck | ACD | 4 | 21/21 | 7/7 | 3.24 |
| 05 | Two Valleys | ABDE | 5 | 24/24 | 6/6 | 4.48 |
| 06 | Gala Night | ABEC | 5 | 29/30 | 10/10 | 3.83 |
| 07 | Low Water | ABCDE | 5 | 23/23 | 7/7 | 5.22 |
| 08 | Ghost Fleet | ABCDE | 5 | 27/28 | 8/8 | 5.18 |
| 09 | Twin Lights | BDGE | 6 | 28/28 | 8/8 | 4.75 |
| 10 | The Silence | DCEF | 6 | 24/25 | 8/8 | 6.84 |
| 11 | Last Train | ACD | 6 | 30/30 | 9/9 | 4.69 |
| 12 | Only Our Voices | ABDEF | 6 | 33/34 | 12/12 | 4.63 |

The app stayed in one process over 562.49 seconds from the pilot’s start through the last result. Proportional set size (PSS) went from 174,266 to 178,423 KiB as the four regions loaded. Android reported a 995 ms cold activity start in this run. Starting the shift, placing Mill Bank, tapping Launch and receiving the complete screenshot of a packet in flight took **4.37 seconds**. This measures a rehearsed path, including input and screen transfer. A new player may spend longer reading.

The [finale result](../screenshots/britain.png) shows 33 deliveries and all 12 urgent letters. [Mission select](../screenshots/campaign.png) recorded all 12 wins. The process stayed in the foreground with no script, runtime or fatal error in its Android log. An earlier 574.15-second run also cleared all twelve.

The 720 × 1280 Android 16 device also [completed all twelve](../screenshots/campaign-compact.png). Activity start was 1,890 ms. The first packet appeared within 3.32 seconds of Start shift. The host-side touch script was interrupted during mission 05. The game stayed open in the same process and finished [Two Valleys at 24/24 and 6/6](../screenshots/valleys.png). After a normal Next tap the pilot continued at 06. The [Highlands result](../screenshots/britain-compact.png) was 33/34 with 12/12 urgent and mean 4.47 seconds. Input and memory records are in [part 1](measurements/campaign-api36-part1.jsonl) and [part 2](measurements/campaign-api36-part2.jsonl). The elapsed clock starts at zero in each file. Part 1 ends before the 05 result. The records contain ordinary tap coordinates, outcomes and memory readings. Capture filenames and redundant frame checks were omitted.

First Light runs about half a minute at normal speed, with no forced wait before launch. The first draft could be perfected with no reaction. Ignoring the early fault now gives 6/7 with Mill Bank, enough to advance. Spending the cell gives 7/7. The second mission is about 80 seconds. The longer boards have approximately two to three minutes of traffic each at 1×. Build time is unrestricted.

### Coastwatch, the same seed twice

On the installed APK, seed 8515 at 1×, the first build placed Silos, Ridge, Steps and Cutting. Guard Ridge at 16 seconds and Silos at 39.5. Move Ridge to Cottages just after call 23 launches at 110 seconds. The direct call can no longer follow its learned path. This is also an [executable test](../../game/tests/run.gd) at tick 1107.

| Held on a connected board | Let the call expire | Retry and resend | Home by the cottages |
| --- | --- | --- | --- |
| <img src="../screenshots/miss-moved.png" width="186" alt="The final call is held after the repeater moves from Ridge to Cottages"> | <img src="../screenshots/miss-result.png" width="186" alt="Loss with 19 of 18 mail and 4 of 4 urgent, showing why the last call matters"> | <img src="../screenshots/rescue-reroute.png" width="186" alt="Resent gold diamond goes via Cutting with Ridge offline"> | <img src="../screenshots/rescue-result.png" width="186" alt="Win with 20 of 23 letters and 5 of 6 urgent"> |

The first attempt lost with both quotas met. The result names Ridge and recommends a resend using the sheltered link. On one-tap retry the same move left the same letter held. Resend around 114 seconds changed the outcome to a win, **20/23 and 5/6**, mean 3.73 seconds. In the exact-tick simulation the winning delivery is at 119.3 seconds and the unattended call expires at 124.6.

In the [gameplay clip](../gameplay.mp4) all five relays are used. A guarded Cutter, a later interrupted route and a recovery on the inland branch lead to the final hop. The squall reaches Ridge at 112.8 seconds and the Cutter at 113.1. The final call is already on the [last link](../screenshots/last-hop.png) and reaches Coastwatch at 113.2. Early on the alert counted to the later attack, so the panel could show one second left while the site was down. The combined warning now counts to the first outage and then to the last recovery.

The 38.4-second video is a sequence of real-time cuts from one 1× run. The capture was made with scrcpy at 720 × 1600, with Android playback recorded to stereo FLAC. The final H.264/AAC file retains the game mix at 48 kHz. The gaps between actions were trimmed. No reconstructed frames, overlays, speed changes or added soundtrack.

### What the player can change

- **Build for speed or redundancy.** On the [Teesside squall run](../screenshots/steel-resend.png), Stacks and Terrace alone failed when left unattended. Adding Yards, protecting Terrace and resending when Stacks went down delivered 16/16 with all four urgent. Terrace is shared by every route. A misleading suggestion to use a backup there was replaced with a site-specific instruction.
- **Pay for height or save a move.** [Blind Beck](../screenshots/beck.png) trades two kit at High Tor against a longer bypass. The original drawing obscured the bypass. The [blind retest](INDEPENDENT.md) delivered 21/21 around the dark relay after moving the scenery and crossings apart.
- **Filter now or save a cell.** On Ghost Fleet a violet broken ring at Lifeboat prompted Filter. The run also used two resends. In the Highlands, a [volunteer](../screenshots/volunteer.png) gave the first guarded relay another path. Two resends helped keep the three flags connected.

| First Light · 720 × 1280 | Ghost warning | Filtered | Highland push |
| --- | --- | --- | --- |
| <img src="../screenshots/first-light.png" width="186" alt="Three tutorial medals on the Android 16 emulator"> | <img src="../screenshots/ghost.png" width="186" alt="Ghost traffic over Lifeboat on the Welsh coast"> | <img src="../screenshots/filter.png" width="186" alt="Filter applied to Lifeboat and a gold letter delivered"> | <img src="../screenshots/push.png" width="186" alt="The Blackout marks Burn and Mast in the Highlands"> |

### A perfect finale using a different response

Only Our Voices, seed 40168, Android 16, 720 × 1280. I replayed this shift at 1× with a simulated camera cutout and five kit. The opening layout was the same ABDEF as in the full campaign. The timing of the first intervention changed the route.

1. Let the first Cutter take Mast. Tap Resend while Mast is down. The call to Isles arrives via North on the eastern branch. Its longer path now avoids Burn.
2. Leave the Ghost at Burn and the western push alone. All three flags still have service. When the next push marks Path and Stone, tap those two masts near the end of the warning. Both stay online.
3. Let the next Cutter take Mast. Spend the final cell filtering North. Stone falls at the end, but the west has recovered. The last gold call floods out and can still arrive.

| Western branch down | Two cells for the east | Last cell at North | All three medals |
| :---: | :---: | :---: | :---: |
| <img src="../screenshots/west-outage.png" width="175" alt="Burn and Mast are offline while the gold call reaches Outpost"> | <img src="../screenshots/east-guard.png" width="175" alt="Both Path and Stone have shields for the eastern push"> | <img src="../screenshots/north-filter.png" width="175" alt="North filters Ghost traffic with the last cell"> | <img src="../screenshots/highlands-gold.png" width="175" alt="Britain online with 34 of 34, 12 urgent and all three medals"> |

The earlier run lost a letter but was slightly faster on average. This one delivered **34/34, 12/12 urgent, 4.77 s mean**, without moving a mast or changing speed. Android reported no runtime or script errors for the game process.

### Retry and persistence

Steel & Spray seed 4998, no response at Stacks or Terrace. The shift ended at 6/13 mail and 2/3 urgent. **One tap** on Retry reset both sites and all four kit, with seed 4998 still shown. The upper bound was **371.21 ms**, timed from before the Android input command to receipt of the full 10 MB raw frame. We then compared its controls with the original empty board. This includes ADB transport.

The same process then completed [40 consecutive place, launch, Back and retry cycles](measurements/retries-api35.jsonl). Every cycle returned matching empty controls. Nine PSS samples in KiB, starting just before the 40 cycles and then every five, were 189522, 188794, 188827, 188847, 188843, 188847, 188891, 188901 and 188905. No crash or process restart occurred. This checks short-term stability and cannot rule out slow leaks.

| Deliberate loss | Same board after Retry | Record recalled |
| --- | --- | --- |
| <img src="../screenshots/steel-loss.png" width="190" alt="The power fault at Terrace costs the shift"> | <img src="../screenshots/retry.png" width="190" alt="The same Steel and Spray layout with the kit refilled"> | <img src="../screenshots/endless.png" width="190" alt="Recalled Endless deal 407 and personal best of 2945"> |

Endless deal 407 began on Low Water. The first shift ended at 23/23 and 7/7, with 2,945 points. The next board was The Silence. An earlier version added the unused supplies bonus before play and labelled the saved shift as campaign mission 10. The corrected build showed **Deal 407 / Shift 02** on the title after reinstalling over the old build with the same test key. Resume opened at 2,945 points, and Best 407 recalled the original map and record from another deal.

## Touch, Android and sound

- A stationary hold surveyed Mill Bank without spending kit. Pinch zoom, drag at zoom, Fit, placement and Undo left the expected layout. New touches dismiss old survey text. A forced system rotation to 90° left the app in portrait. The system setting was restored.
- Home on First Light during a seven-second warning, twelve seconds in the background, then foreground and Pause & plan showed the same seven seconds and two delivered letters. After Home and a force-stop of the backgrounded task, Resume shift restored the same warning. Guard and resume finished 7/7. This tests an orderly background save before process death. Simulated truncation separately exercised the backup, then safe defaults when both files were damaged.
- A same-key upgrade retained Music 40, Effects 65, Ambience 15, mute, reduced motion, touch feedback off and 30 FPS. The default mix was restored afterwards.
- On API 36 a Back key from Settings could skip Pause, and a Back key on the board could open and instantly close Pause. Edge-swipe and navigation-bar Back worked. The controller now combines paired system callbacks within 120 ms. Replays on the smaller display confirmed board → Pause → Settings → Pause → board, plus an edge swipe and a tap on Android’s visible Back button. App buttons remain immediate. The Godot template has both an [activity callback](https://github.com/godotengine/godot/blob/4.8-stable/platform/android/java/lib/src/main/java/org/godotengine/godot/GodotActivity.kt#L150-L151) and a [key event path](https://github.com/godotengine/godot/blob/4.8-stable/platform/android/android_input_handler.cpp#L135-L139).
- Early cold launches could disappear during Android resource overlay changes. This was reproduced by changing navigation mode. [Template preparation](../../tools/prepare_android.py) now sets the [assetsPaths configuration bit](https://github.com/aosp-mirror/platform_frameworks_base/blob/android-16.0.0_r1/core/res/res/values/attrs_manifest.xml#L995-L997) on the one matching game activity before alignment and signing. Android can pass the change through to the existing renderer. Three round trips between button and gesture modes kept the same live process. The disposable emulator test repeats the switch. Some subsequent emulator boots logged a cached-shader warning and recompiled successfully.
- The [audio report](AUDIO.md) includes digital silence at mute and Home, independent bus checks, waveform matching, seam timing and mono analysis. No microphone was used. No acoustic listening test, tactile strength measurement, battery or thermal benchmark was performed.

### Camera cutouts

The 720 × 1280 Android 16 emulator exposed a line of the last mission’s dispatch crossing a separator. The About button also hid a line about licences. A larger simulated cutout extended 136 px from the top, past the old 106-unit cap. The app now sizes the safe area from Android’s reported rectangle, checks it on focus, and moves the wordmark and beacon together. The guide measures wrapped lines before laying out its rows. The footer reserves space for its controls.

I used the Android tall and double cutout overlays, saved the five-relay board, installed a same-key update, launched from cold and resumed with all flags linked. Both [guide pages](../screenshots/guide-cutout.png), Settings and [About](../screenshots/about-cutout.png) were checked again before playing the full shift above. The cutout area is blank in an Android screenshot. The reserved pixels at the top stay clear of the controls. The overlay was then disabled.

## Frame pacing

[SurfaceFlinger measurements](../../tools/frame_times.py) used actual present times on the app’s SurfaceView. Each row is about a minute of Steel & Spray at 1× on the 1080 × 2400 emulator with hardware graphics. Same seed 4998, same three placements, same guards at approximately 14 and 40 seconds. No video recording during the samples. The linked data are relative nanoseconds from the first present in each run.

| Target | Samples | Mean FPS | Median ms | p95 ms | p99 ms | Max ms | Intervals over 50 ms |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| [60](measurements/steel-60.json) | 3,491 | 57.76 | 16.67 | 20.11 | 33.77 | 93.94 | 7 |
| [30](measurements/steel-30.json) | 1,813 | 29.99 | 33.33 | 49.53 | 50.27 | 83.06 | 53 |
| [60, another emulator booting](measurements/steel-60-extra.json) | 3,350 | 55.08 | 16.71 | 30.36 | 50.88 | 134.24 | 38 |

An earlier build repeatedly redrew the chart and lettering. Caching those layers and animating the traffic separately improved frame pacing. There is still visible jitter, especially under host load. The 30 FPS setting held its average but did not deliver every frame in 33 ms. All three plays delivered 16/16 with 4/4 urgent. Actual frame rates will depend on the phone.

## Build and reproduction

[Android build instructions](../../README.md#build-from-source) run the checks in the same order as CI. The ordinary release template includes arm64-v8a and x86_64. The preparation step also supplies the themed-icon alias missing from the exported archive. The build enforces 16 KB ZIP alignment, verifies signatures and checks that no permission is requested. [APK inspection](../../tools/check_apk.py) opens the archive and resolves the campaign, font and legal notices, sounds, artwork and imports. It rejects missing or duplicate entries and test scripts or signing keys in the package.

On two local exports of revision [15f80be](https://github.com/gadgethd/hop-or-drop/commit/15f80be07282519d7696fd0e692022152240c137), one from an independent clean clone, 297 of the 301 ZIP entries were identical byte for byte. The remaining entries were the three signature records and Godot’s asset index, whose file order depends on filesystem enumeration. An earlier comparison also caught an automatically generated scene node ID. It is now stored explicitly in [main.tscn](../../game/main.tscn), which [Godot reads during import](https://github.com/godotengine/godot/blob/4.8-stable/scene/resources/resource_format_text.cpp#L203-L205). The checker prints a separate **content** digest of sorted UTF-8 paths, a zero separator and each file’s binary SHA-256, excluding those four variable records. Both exports measured `b95c2f437f214c3719ffd7e9e352790d3ed81c29231c7f38a46e9ca3e9603378`. Use the artifact’s **SHA256SUMS** to verify the exact signed APK.

All 73 imported resources matched the packaged bytes on the exporting machine. Rebuilding the kit in Blender yielded a maximum change of 1/255 in 3,721 of 163,967,232 channel values across 33 PNG files. All 36 synthesised audio files rebuilt byte for byte. [Authoring commands and licences](../ASSETS.md)

### Repeat the touch checks

Use an isolated 1080 × 2400 API 35 emulator at 420 dpi. The campaign pilot also has a 720 × 1280 layout calibrated on API 36 at 320 dpi. The retry and sound tools require the tall display. Turn on airplane mode, turn off Wi-Fi and dismiss the system’s first immersive-mode notice. Use the [installed test APK](../../README.md#install-the-apk). The following commands assume Python with Pillow, ADB on PATH, a fresh title screen and an unused output directory. The pilot records its inputs, outcomes, PSS and screenshots. It does not touch any profile directly.

```bash
serial=emulator-5602
python3 tools/play_campaign.py "$serial" .work/uk --title
# Select Steel & Spray through Missions, seed 4998, empty board.
python3 tools/check_retries.py "$serial" .work/retries --count 40
# Run during a normal-speed shift with the chosen FPS setting.
python3 tools/frame_times.py "$serial" 60 .work/present-times.json
```

The default pilot taps the speed button twice in each mission. To reproduce the normal-speed run on a fresh profile, use `python3 tools/play_campaign.py "$serial" .work/uk-normal --title --speed 1`. To start at an unlocked board, open its empty map first, omit `--title` and specify `--first` and `--last` with mission numbers. The tap coordinates are specific to the emulator sizes and insets above.

For the paired Coastwatch test, follow the timed recipe above without changing speed. For sound, use the separate [playback capture commands](AUDIO.md#reproduce). The CI smoke test uses its own temporary offline 720 × 1280 API 35 emulator and does not need Pillow.
