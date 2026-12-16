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

A local APK run with the same regional beds and rescue effect measured the following values. Amplitudes depend on the Android mixer and the type of capture. The timing measures are digital, with no inference about acoustic loudness.

| Test | Observation |
| --- | --- |
| Faders at zero, master mute, Home | Digital silence throughout the sampled windows, including a sound-check attempt while muted |
| Default, isolated rescue, return | Peaks of −14.34, −5.69 and −13.49 dBFS respectively |
| Rescue identity | 0.999946 correlation |
| Teesside score | 48.000479 s, seam 0.999956, repeat 0.999953 |
| Estuary | 28.000271 s, seam 0.999670, repeat 0.999941 |

The first longer recording used Android's separate remote-submix volume and was interrupted before the ambience segment finished. The checks above use three complete playback captures. A second set can be taken directly from the downloaded artifact with the same tools.

[Source checks](../../audio/check.py) decoded all 27 effects and nine loops, including final-call audio. Highest peak was −3.22 dBFS. The largest stereo-to-mono RMS change was 0.404 dB. The largest loop boundary step was 0.003252 of full scale. Every one-shot retained energy within the test band. The full regional set was checked for decoded joins, loop flags and matching imports. The two Teesside beds received the extra on-device waveform check. No physical speaker, headphone listening test or vibration-strength assessment was available.
