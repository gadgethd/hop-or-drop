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

The [final local APK pass](measurements/audio-api35.txt) on 16 December 2026 measured the following values. Amplitudes depend on the Android mixer and the type of capture. The timing measures are digital, with no inference about acoustic loudness.

| Test | Observation |
| --- | --- |
| Faders at zero, master mute, Home | Digital silence throughout the sampled windows, including a sound-check attempt while muted |
| Default, isolated rescue, return | Peaks of −12.55, −5.72 and −14.46 dBFS respectively |
| Rescue identity | 0.999213 correlation |
| Teesside score | 48.000479 s, seam 0.999919, repeat 0.999928 |
| Estuary | 28.000271 s, seam 0.999696, repeat 0.999928 |

The first longer recording used Android's separate remote-submix volume and was interrupted before the ambience segment finished. The checks above use three complete playback captures. The [muted Settings screen](../screenshots/mute.png) shows the sound check responding without playback. All three captures finished with the default mix restored.

[Source checks](../../audio/check.py) decoded all 27 effects and nine loops, including final-call audio. Highest peak was −3.22 dBFS. The largest stereo-to-mono RMS change was 0.404 dB. The largest loop boundary step was 0.003252 of full scale. Every one-shot retained energy within the test band. The full regional set was checked for decoded joins, loop flags and matching imports. The two Teesside beds received the extra on-device waveform check. No physical speaker, headphone listening test or vibration-strength assessment was available.

## Coastwatch in play

For the [gameplay clip](../gameplay.mp4), the source was the Android stereo playback stream at 48 kHz on the tall emulator. The cuts keep the recorded samples at their original speed, using the measured audio start offset for each captured section. Very short fades at the edits avoid clicks. The final decoded file is 38.4 seconds, peaks at −3.23 dBFS and includes the full victory phrase.

The mandatory call matched the original cue at 13.073 seconds in the uncut last section (0.98141 normalised correlation) and 30.132 seconds in the final video (0.98146). The Cutter cue matched at 9.978 seconds (0.89811) and the win cue at 34.916 seconds (0.88897) in the edited clip. These are matches inside an active mix. The isolated bus tests above use stricter thresholds.
