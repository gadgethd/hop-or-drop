# Release checklist

See the [release report](README.md), [independent test](INDEPENDENT.md) and [playback checks](AUDIO.md) for results and repeatable steps. The Android runs used dedicated emulators. Physical phone, speaker and headphone checks remain unverified.

- [x] Pin MeshCore reference, follow two packet journeys and document deviations.
- [x] Twelve UK scenarios, four regional kits, expansion example, seeded Endless Shift.
- [x] Validate the graph, packet routing, event director, scoring, progress and recovery, including negative controls.
- [x] Replay winning and losing plans at legal budgets. Exercise alternate builds, easy and harsh seeds, compare retries.
- [x] Inspect Blender outputs, provenance, animation and packaged imports.
- [x] Verify generated audio, buses, mute, mono fold-down, limits, looping and lifecycle.
- [x] Clean Android export, permission and signature audit.
- [x] Offline cold start, normal taps through the campaign, first packet and retry timings.
- [x] Storm recovery, Ghost traffic, Cutter, Blackout push, loss and finale.
- [x] Independent playtest, address the highest-impact findings, repeat affected cases.
- [x] Two screen sizes, zoom and pan, rotation, Back, background, relaunch and saved settings.
- [x] Extended session, retries, frame pacing, memory observations and crash logs.
- [x] In-game captures, README and user-facing build instructions.
- [x] [Private GitHub repository, pushed revision, Actions, downloaded checksum, fresh install and launch](HOSTED.md).
