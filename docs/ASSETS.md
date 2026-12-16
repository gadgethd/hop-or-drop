# Art, sound and provenance

The game, lettering, map shapes, site names, dialogue, characters, Blender kit, synth patches and compositions were made for Hop or Drop. No external models, texture sheets, maps, radio recordings, sound libraries or station logos were imported. All map geometry is fictional. Gameplay captures in this repository come from the Android app. The Blender source below is for editing.

## Dioramas

Open [Harbour.blend](../art/Harbour.blend) in **Blender 4.5.18 LTS**. Its 67 objects include the two animated impellers parented to the Cutter. Scrub frames 1–6. Each rotor turns about its own hub, in opposite directions. The next sample closes a third of a turn on the three-blade mesh. The disk and body share a base pivot for positioning over the chart. [Cover.blend](../art/Cover.blend) contains the 183-object harbour scene, camera, materials and lighting for the title. Both files can be opened without linked libraries.

[kit.py](../art/kit.py) builds the low-poly meshes in decimetres with Z up, assigns shared flat materials per face and instances geometry across a scene. [chart.py](../art/chart.py) builds terrain, waterways, ridgelines, roads and settlements around the mission sites. [cover.py](../art/cover.py) supplies the title and launcher art. Subdued diffuse materials, emissive windows, warm sunlight and blue bounce are baked with Cycles. Godot composites the interactive flags, links, letter shapes, weather, rotor frames, type and warning timers over the orthographic art. The static chart redraws on state changes while the overlay animates independently.

| Region | Features to look for | Listen for | Decision |
| --- | --- | --- | --- |
| Teesside | Furnace stacks, terrace rows, crane | Harbour horn against a pulsing industrial hum | Speed on Ridge or a sheltered backup by the cottages |
| Pennines | Mill, stone walls, viaduct | Wind over wire and short rising calls | Spend two kit on height or take a weaker way through the valley |
| Welsh coast | Striped beacon, trawler, quayside cottages | Washing surf and a high buoy bell | Cross before high water or keep a route inland |
| Highlands | Snow, crofts, standing stones | Open fifths, sparse reed and gusts | Hold cells back for a second dead zone while serving distant flags |

### Rebuild

The scripts are the repeatable source. Editing the saved scenes directly is useful for experiments. Port changes back into the scripts to retain them across a regeneration. Run these commands from the repository root with Blender 4.5.18 on PATH. CPU rendering is the default. The reference used `HOP_DEVICE=OPTIX` on an RTX 4060 Ti.

```bash
# Optional authoring step. Regenerates Harbour.blend and the shipping PNGs.
HOP_SAVE=1 blender -b -t 6 --factory-startup --python-exit-code 1 \
  -P art/bake.py -- kit sprites title icon maps
# Editable Cover.blend and map scenes are written to .work/render.
# Copy the cover to art/ if the new scene is to be committed.

# Render again into a separate directory and compare the decoded pixels.
HOP_PROOF=1 blender -b -t 6 --factory-startup --python-exit-code 1 \
  -P art/bake.py -- sprites title icon maps
python3 -m pip install Pillow  # in a virtual environment
python3 art/compare.py
```

Pass a two-digit mission ID in place of `maps` to render one board. The comparison covers 12 charts at 1440 × 2016, 17 transparent sprites at 320 × 320 including six Cutter frames, a 1296 × 2916 cover and three icon images. GPU denoising can vary at the last bit. Compare the same backend and sample count. The script checks dimensions, modes and every channel, failing on a change above 1/255 or changes to more than 0.02% of values. PNG export time metadata is ignored. Final Android export checks each imported resource byte for byte against its actual packaged payload.

## Sound

[score.py](../audio/score.py) synthesises stereo buffers at 32 kHz from oscillators, seeded noise, filters, envelopes and delays. The four 64-beat scores answer a rising D–A–E call at different tempi. Their lengths are 48, 44, 40 and 56 seconds. A 16-second detuned Blackout figure comes forward on hostile incidents. Four 28-second weather beds crossfade with their regions. The 27 one-shots include a two-part physical latch for placement, a pitched hop, weak-link grain, a falling drop, the Coastwatch call sign and a separate rescue cadence. The radio voice uses filtered harmonics and noise. No speech recordings are used.

[radio.gd](../game/core/radio.gd) keeps two music and ambience pairs for transitions, a threat player and ten effects voices. Three voices carry ordinary packet cues, four carry other effects and three are reserved for urgent feedback. The hop scale rises through six intervals. Critical alerts duck the music and air. A master hard limiter has a −1.6 dB ceiling. Music, Effects and Ambience have independent sliders and Mute all silences the master. Losing focus pauses the players and silences output. Touch feedback is optional and uses Android view feedback, subject to system settings.

```bash
python3.13 -m venv .work/sound
.work/sound/bin/python -m pip install -r audio/requirements.txt
.work/sound/bin/python audio/score.py
.work/sound/bin/python audio/check.py
git diff --exit-code -- game/audio
```

The reference used Python 3.13.18 and the versions in [requirements.txt](../audio/requirements.txt). The Ogg writer fixes stream serials and page checksums for repeatable builds. The decoder checks all frames, peaks, mono fold-down, a 290–5100 Hz bandpass and loop joins. [Android testing](qa/README.md) covers actual playback. A digital fold-down cannot test a particular speaker or headphones.

## Third-party components

- The engine and Android templates come from [Godot 4.8 stable](https://github.com/godotengine/godot/releases/tag/4.8-stable). The app includes the [MIT licence](../game/credits/Godot-LICENSE.txt) and [third-party notices](../game/credits/Godot-COPYRIGHT.txt).
- [Inter](https://github.com/rsms/inter) SemiBold and Inter Display Bold and Black are unmodified files from Fedora's `rsms-inter-fonts-4.1-3.fc44`. Copyright the Inter Project Authors. [SIL Open Font License 1.1](../game/fonts/LICENSE-Inter.txt).
- [Source Code Pro](https://github.com/adobe-fonts/source-code-pro) Bold is the unmodified OTF from `adobe-source-code-pro-fonts-2.042.1.062.1.026-9.fc44`. Copyright Adobe. [SIL Open Font License 1.1](../game/fonts/LICENSE-SourceCodePro.txt).
- MeshCore was a [research reference](MESHCORE-RESEARCH.md). No MeshCore code, marks, live mesh data or real identifiers are packaged. The game is independent.
- Blender, Python and the synthesis libraries are authoring tools. The APK build needs none of the authoring dependencies. The game does not grant a separate public licence to the original code, art or music.
