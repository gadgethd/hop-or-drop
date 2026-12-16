# Blind playtest and follow-up

16 December 2026, 21:36–21:59 UTC. An independent AI playtester who had no level-building role received the APK and a dedicated offline 720 × 1280 Android emulator. It learned from the interface, used Android taps, swipes, Back and normal app launches, and reported observations from screen captures. It had no source access as part of the test, route list, edited save or unlock shortcut. This is automated playtest evidence. No human participated.

## Nine completed runs on the first development APK

These results describe an earlier build. The fault in First Light and the layouts in Blind Beck and Two Valleys changed after this pass.

| Shift | Choice | Mail | Urgent | Outcome |
| --- | --- | ---: | ---: | --- |
| First Light | Mill Bank | 7/7 | 2/2 | All medals |
| First Light | Jetty only | 7/7 | 2/2 | Slower, missed Fast route |
| Steel & Spray | Stacks and Terrace | 12/16 | 3/4 | Lost by one letter |
| Steel & Spray | Yards, Slipway, Terrace | 16/16 | 4/4 | All medals |
| Coastwatch | Moved Silos to Steps, then Cutting and Cottages | 22/23 | 6/6 | Won with the compulsory letter |
| Blind Beck | Ford and High Tor | 15/21 | 5/7 | Lost by two |
| Blind Beck | Crag, Bracken and Stile | 19/21 | 6/7 | Thrifty |
| Two Valleys | Clough, Top and Old Pit, with Walker | 20/24 | 5/6 | Fast route and Thrifty |
| Blind Beck | Crag, High Tor and Bracken | 21/21 | 7/7 | Reliable, previous Thrifty retained |

## What changed

The most serious finding came from watching a resend in Blind Beck. The Crag–Bracken bypass appeared to run straight through the dead High Tor relay. The route worked, but the picture gave the player good reason to doubt it. Sites and scenery were moved apart, and the weak symbol, blocked markers and warning labels were checked on the shorter display.

| Before | New route during outage | Resend past High Tor | Result |
| --- | --- | --- | --- |
| <img src="independent/old-crossing.png" width="170" alt="Original route appears to pass through High Tor"> | <img src="independent/failure.png" width="170" alt="High Tor offline with the eastern route still available"> | <img src="independent/bypass.png" width="170" alt="Letters rerouted through Bracken while High Tor is still offline"> | <img src="independent/restored.png" width="170" alt="All 21 letters delivered, including seven urgent"> |

- The old press handling sometimes spent kit on a nominal 780 ms survey. Android can deliver [a second DOWN on long press](https://github.com/godotengine/godot/blob/4.8-stable/platform/android/java/lib/src/main/java/org/godotengine/godot/input/GodotGestureHandler.kt#L98-L115). The controller keeps the original pointer and timestamp, honours that flag, shows hold progress and cancels placement after movement. A later check also caught a survey tooltip left over after a new placement.
- Terrace was the only route to Shelter, yet a fault there suggested a second route. Advice now distinguishes a mandatory site, an available backup, spent cells and exhausted resends. Loss panels compare totals with goals. A tick marks each live goal once met.
- Countdown positions now avoid nameplates where space permits. Simultaneous labels at one site give the newer outcome priority. The seed, weak Jetty choice, completion count and singular drop wording were clarified.
- First Light originally allowed a perfect win without a response. An early six-second fault now gives a reason to guard, while missing it still leaves a winning score.

## Focused replay

On two replacement APKs the tester retained five completed missions and the earned medals. With the new First Light fault it scored 6/7 when ignoring it and 7/7 with Guard. Both runs delivered the two urgent letters. Nominal 500 ms and 780 ms stationary presses left the kit count unchanged at [Mill Bank at 60 FPS](independent/survey.png) and [High Tor at 30 FPS](independent/high-tor.png). At Blind Beck, it guarded Crag twice and let High Tor go offline. The rerouted wave delivered 21/21 and 7/7 urgent in a mean 4.93 seconds per letter.

The tester still found a Ford–Crag crossing hiding the Mill–High Tor cross. The marker was moved to 30% of its line. The follow-up covered First Light and Blind Beck. The longer full-campaign and downloaded-APK passes were separate operator tests.
