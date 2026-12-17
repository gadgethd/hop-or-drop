# Android audio check

The digital test uses an isolated Android 15 x86_64 emulator at 1080 × 2400, 420 dpi, in airplane mode with Wi-Fi off. Music volume is 15/15. scrcpy 5.0.1 records **Android playback** as stereo FLAC at 48 kHz with host playback disabled. It never selects the microphone. FFmpeg decodes to 16-bit PCM. The game has no audio capture permission. Do this on a clean dedicated test emulator with no other media running.

## Reproduce

Install the APK, open the title, tap Settings and start at Music 65, Effects 85, Ambience 55, Mute all off. Use a new directory under `.work`. Supply the specific emulator serial, for example `emulator-5602`. Leave the controls alone during recording. Check the start and end screens to confirm the default settings.

```bash
serial=emulator-5602
out=.work/recordings
tools/record_audio.sh "$serial" "$out" controls
tools/record_audio.sh "$serial" "$out" music
tools/record_audio.sh "$serial" "$out" air
.work/sound/bin/python audio/verify_capture.py \
  "$out/controls.wav" "$out/music.wav" "$out/air.wav"
```

The recording tool issues ordinary Android taps at the tested device coordinates. The playback analyser uses the environment from [the sound build](../ASSETS.md#sound). Use a new folder for another pass. The control test depends on the measured action times. If start-up takes longer on another machine, inspect the timestamps against the signal. The analysis deliberately uses windows away from transitions.

| Capture | What must happen |
| --- | --- |
| Controls, 47 s | Audible default waveform. Drop Music and Ambience to zero. Hear the isolated Sound check rescue. Turn down Effects too and repeat the test. Restore all three, turn Mute all on, try Sound check, unmute, press Android Home for six seconds and bring the task back. |
| Music, 60 s | Ambience at zero. At least one complete 48-second Teesside score cycle, including a genuine seam between the last and first second. |
| Air, 40 s | Music at zero. At least one 28-second estuary cycle, including its seam. |

For controls, the analyser requires a nonzero peak in all five expected playback windows and exactly zero in the four quiet windows. It matches the full 2.03-second rescue sound against the shipped WAV resampled to 48 kHz. For each bed it searches for the last and first second of the decoded source joined together. It independently looks for the first three seconds of the recording one cycle later. Both normalised correlations must exceed 0.98. The measured period must differ from the source by less than 5 ms.

## Observations

The [local APK pass](measurements/audio-api35.txt) on 16 December 2026 measured the following values. Amplitudes depend on the Android mixer and the type of capture. The timing measures are digital, with no inference about acoustic loudness.

| Test | Observation |
| --- | --- |
| Faders at zero, master mute, Home | Digital silence throughout the sampled windows, including a sound-check attempt while muted |
| Default, isolated rescue, return | Peaks of −12.55, −5.72 and −14.46 dBFS respectively |
| Rescue identity | 0.999213 correlation |
| Teesside score | 48.000479 s, seam 0.999919, repeat 0.999928 |
| Estuary | 28.000271 s, seam 0.999696, repeat 0.999928 |

The first longer recording used Android's separate remote-submix volume and was interrupted before the ambience segment finished. The checks above use three complete playback captures. The [muted Settings screen](../screenshots/mute.png) shows the sound check responding without playback. All three captures finished with the default mix restored.

On 17 December I repeated the three recordings on the [downloaded APK](HOSTED.md) after the full campaign, replays and video capture, still in the original process. [The measurements](measurements/github-audio.txt) again showed digital silence in all four quiet windows and a return to playback after Home. The isolated rescue scored 0.999742. The score period was 48.000479 s (seam 0.999962, repeat 0.999841) and ambience was 28.000271 s (seam 0.999739, repeat 0.999920). All three settings returned to 65/85/55 and mute was off.

[Source checks](../../audio/check.py) decoded all 27 effects and nine loops, including final-call audio. Highest peak was −3.22 dBFS. The largest stereo-to-mono RMS change was 0.404 dB. The largest loop boundary step was 0.003252 of full scale. Every one-shot retained energy within the test band. The full regional set was checked for decoded joins, loop flags and matching imports. The two Teesside beds received the extra on-device waveform check. No physical speaker, headphone listening test or vibration-strength assessment was available.

## Coastwatch in play

For the [gameplay clip](../gameplay.mp4), the source was the Android stereo playback stream at 48 kHz on the tall emulator running the `f60a94e` download. Correcting timestamp jitter with asynchronous resampling on a first edit reduced the Cutter and victory matches below 0.24. I redid the cuts at the original sample rate with measured audio offsets of 93, 77 and 83 ms for the three source recordings. Short fades at the edits avoid clicks. The final decoded file is 38.4 seconds, peaks at −3.28 dBFS and includes the full victory phrase.

The mandatory call matched the original cue at 12.304 seconds in the uncut last section (0.98566 normalised correlation) and 30.087 seconds in the final video (0.98570). The Cutter matched at 10.209 seconds (0.89905), the rescue at 25.505 seconds (0.82966) and the win at 34.940 seconds (0.89818) in the edited clip. These are matches inside an active mix. The isolated bus tests above use stricter thresholds.

## What played in the downloaded APK

The [revised GitHub build](HOSTED.md) also ran at 1× with its normal mix on Android 15. The captures below came from the game’s playback stream during the scored campaign. The isolated tests measure whether a loop joins and repeats cleanly. The campaign recordings check which sources play while other voices enter and the levels change.

[The mix analyser](../../audio/verify_mix.py) folds each recording at each candidate loop length and calculates whole-recording normalised cross-correlation at every possible starting phase. It uses a single fixed 10 parts per million timing correction from the isolated Android periods above, emphasises higher frequencies and normalises local energy. It tests each music cue against the other three regional scores and each ambient cue against the other three ambiences. A match needs a score above 0.12 and more than twice the strongest alternative. Because both players start together, their inferred start times must agree within 5 ms modulo the greatest common divisor of their loop lengths.

To reproduce, connect only to an isolated emulator running the test app. Use the Sound build environment with NumPy, SciPy and SoundFile. Record one region at a time from the build screen, with no other Android media playing. Use a new folder. Leave the controls at the default mix and dispatch the wave as usual. For the example below, play Coastwatch. Build all five masts. Guard the first Cutter and the squall at Silos. Let the second Cutter take Ridge, then resend the held letter. Use a 121-second capture to include the final call.

```bash
out=.work/recorded-mix
mkdir -p "$out"
scrcpy -s "$serial" --no-window --no-video --no-playback --no-control \
    --audio-source=playback --audio-codec=flac --time-limit=121 \
    --record="$out/tees.mka"
ffmpeg -i "$out/tees.mka" -c:a pcm_s16le "$out/tees.wav"
.work/sound/bin/python audio/verify_mix.py tees "$out/tees.wav" \
    --encounter cutter --hops --crackle --cues squall guard resend rescue deliver last_call
```

The optional cue checks use a full one-shot reference at normal pitch with a 0.60 correlation threshold. The Blackout layer can start and stop many times. For a sustained warning, the test searches for its phrase from seconds 2 to 6, after the fade, then requires the incident cue within 50 ms of the inferred start. The phrase must exceed 0.50 and the cue must exceed 0.60.

The encounter check identifies the strongest phrase in a recording. In The Silence I initially paired it with a push. The timing disagreed. The two push warnings matched at 11.082 and 87.151 seconds. At the inferred start of the strongest phrase, 62.306 seconds, the Cutter matched at 0.9123 and the push at only 0.0449. A guard can end a warning before the full phrase plays.

### Regional playback

The [measurements and commands](measurements/live-mix.txt) cover 939 seconds of live campaign audio across eight missions, plus a deliberate loss on Steel & Spray. Each pair below gives the correlation for the expected track followed by the best match from another region. A cue with a changing level can score well below one in a busy mix. The music and ambient loops agreed on the start to within one 8 kHz sample in all nine recordings. Across these recordings the highest sample peak was −2.66 dBFS and folding to mono reduced RMS by at most 0.076 dB.

| Mission | Music, expected / other | Ambience, expected / other | Examples found in the mix |
| --- | ---: | ---: | --- |
| Steel & Spray | 0.468 / 0.058 | 0.484 / 0.014 | Squall, fault, relay offline, held letter |
| Coastwatch | 0.344 / 0.039 | 0.478 / 0.013 | Cutter, Blackout music, resend, rescue, final call |
| Blind Beck | 0.456 / 0.049 | 0.583 / 0.015 | Fault, squall, Cutter |
| Gala Night | 0.354 / 0.034 | 0.556 / 0.013 | Festival, filter, rescue |
| Low Water | 0.376 / 0.034 | 0.596 / 0.015 | Tide, fault, rising hops |
| Ghost Fleet | 0.272 / 0.028 | 0.560 / 0.013 | Ghost, filter, Cutter, resend |
| The Silence | 0.225 / 0.029 | 0.604 / 0.013 | Push, Cutter, Ghost |
| Only Our Voices | 0.193 / 0.027 | 0.574 / 0.011 | Volunteer, push |

The first Steel & Spray recording started too late to catch placement clearly. For the separate loss test I started recording before touching the map. The click matched at 2.311 seconds (0.8102), a relay going offline at 22.954 (0.8564), a dropped letter at 38.859 (0.9425) and the defeat phrase at 63.797 (0.8120). Each test used the corresponding source file. The rescue and win sounds were checked on successful runs.

### A letter in flight

The 115.80-second Coastwatch capture includes a Cutter warning at 62.770 seconds. The inferred start of the Blackout theme matched that time to the nearest millisecond. At 74.085 seconds the operator used Resend. The rescue phrase arrived at 79.279 seconds. On the longer route the next three hop notes rose at **81.973, 83.072 and 84.179 seconds**. The last call sign matched at 110.951 seconds with correlation 0.9817.

- `--hops` looks for a sequence in a 1× recording. The expected pitches are 1, 1.12246 and 1.25992 times the original sample rate. A learned route with clear links takes ten ticks plus one turn tick between relays. Each of the three matches must exceed 0.60 in order with 1.1 s spacing, allowing 80 ms either way. Coastwatch scored 0.7466, 0.7932 and 0.8566. The two-relay Steel & Spray route failed the third-note check as expected.
- `--crackle` checks a noise burst which was hard to separate from simultaneous lower notes. The full-band correlation on Steel & Spray was only 0.4011. At the original 48 kHz capture rate, comparing the same 2–5.1 kHz band on the recording and the entire reference gave 0.9918 at 68.972 s. This test requires 0.90. It confirms presence in the mix. It cannot tell us how clearly a listener would hear the crackle.

### Negative controls

I ran the same checks with requests that should fail. All five were rejected.

| Recording | Deliberately wrong request | Observation |
| --- | --- | --- |
| Steel & Spray | Welsh score | 0.0579 compared with 0.4681 for Teesside |
| Steel & Spray | Blackout during a storm | Phrase score 0.2496 |
| Steel & Spray | Three rising notes on a two-relay route | Third pitch scored 0.0256 |
| Blind Beck, Ford, High Tor and Crag | Weak link on clear ground | 0.1616 in the crackle band |
| Gala Night | Ghost instead of festival traffic | 0.1237 for Ghost, 0.7682 for festival |
