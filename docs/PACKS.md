# Region packs

[The working sample](sample-region.json) is a small fixture outside the Android project. It reuses the first UK board, adds a tidal ice road and a costlier hut, and makes the hut hold each letter for seven extra ticks. The test loader registers it in a temporary archive, verifies the new economics and forwarding delay, then plays a winning run. It adds no expansion to the shipped campaign.

## Authoring a pack

1. Copy the sample into `game/campaign/<stem>.json`. Append the stem to [index.json](../game/campaign/index.json). Preserve existing order and IDs for saved progress. For this portrait menu, author up to three missions per region.
2. Pick three palette colours for chart headings, region captions and the map wash. Supply a place, an operator and a short radio call. The brief appears on an empty board. The lesson appears while connecting flags and the success line appears on a win.
3. Supply the map art. `art.cover` and mission `map_art` are names in `game/art` without the extension. A missing `map_art` uses `art.map_prefix` followed by the mission ID. Use 1440 × 2016 PNGs for the full 900 × 1260 logical chart. The playable 720 × 960 area starts 90 units in from each side and 150 down. Coordinates increase down and right. `layout` selects the Blender generator plan for a UK map. A new pack can use a separately authored image directly.
4. Set `music` and `ambience` to the suffixes of `score_` and `air_` entries in [bank.json](../game/audio/bank.json). Commit the sounds, their import settings, and the updated bank. Use the same loop and mix tests as the UK pack.
5. Give each mission a unique string ID. Use one-character site IDs. Reserve S for the origin. Other roles are determined by site type. A site row is the displayed name, X, Y and type. Keep centres at least 118 logical units apart. Check the short chart for unrelated links passing through pads.
6. List undirected edges. `SA` is clear, `AB~` is weak, and `BT!` is blocked. A decorated edge still uses only two site letters. `markers` can move a symbol along a line, e.g. `{"SC":0.30}`. It never changes routing.
7. Add missions to the acceptance routes and fixture counts under `game/tests` and `tools/play_campaign.py` if extending the shipping catalogue. Those checks deliberately pin the release roster. Play both good and bad routes on the short and tall displays before shipping.

## Rules and units

| Field | Interpretation |
| --- | --- |
| `source`, `town` | Fixed endpoints. Towns receive only their own letters. |
| `roof`, `safe`, `exposed`, `peak` | Build sites. A peak defaults to two kit, the others to one. Author the event target list to expose only appropriate sites. |
| `guest`, `tide` | A volunteer becomes available for free during the specified interval. Tidal hardware can be built, but it goes offline at high water even with a cell. |
| `terrain_types` | Optional per-type `kind`, `cost`, `sprite`, survey `note` and `extra_turn_ticks`. An alias inherits the behaviour of its kind. Use positive costs, whole nonnegative delays and a matching player hint. |
| `rules`, `overrides` | Pack defaults and mission changes for `clear_ticks`, `weak_ticks`, `guard_ticks`. Defaults are 11, 23 and 210. Use a clear delay ≥ 2 and a strictly larger weak delay. Direct travel saves one tick per link. |
| `budget`, `moves`, `cells`, `retries` | Maximum active kit, live edits, guards or filters, and resend charges. Building and undoing before launch costs no moves. |
| `packets`, `gap`, `targets` | Dispatch count, tick spacing and repeating town sequence. The first letter leaves immediately. `targets` defaults to T. A tick is 0.1 s of game time. |
| `urgent`, `must`, `priority`, `need` | One-based urgent and compulsory indices, minimum urgent delivered and minimum total delivered. Urgent letters also count towards the total. Reach every flag. The UK mandatory-call copy is specific to Coastwatch. |
| `limit` | Maximum number of intermediate repeaters, excluding both endpoints. |
| `speed_par`, `par` | Maximum mean travel time in ticks and peak kit deployed after launch for the two corresponding medals. The third requires no drops. |
| `risk`, `weights` | Whole cost cap and regional likelihoods for alternative event kinds. Missing weights default to 1. |
| `loss_hints` | Optional object keyed by site ID. Supply a short counterplay tip for a letter lost there. The result pairs that tip with the recorded cause. |

## Event cards

A card follows `[hitSeconds, kindOptions, siteOptions, durationSeconds, jitterSeconds, warningSeconds]`. The last two values are optional. The first letter of a site ID is never a real address. For example, `[67,"push","AD",17,2,12]` warns for twelve seconds before both A and D fall inside a temporary dead zone. The hit is within two seconds of 67. The duration may vary by up to two seconds when jitter is enabled. The minimum duration is six seconds.

A pipe separates alternatives. An unseparated group is simultaneous. `"squall|cutter"` draws one kind using the pack weights. `"B|C"` gives a choice of single targets. Cutters, faults, festival surges and ghosts prefer an occupied eligible site when the warning appears. The selected target then stays fixed. Tide, squall, push and volunteer use their drawn mask, including vacant sites. Keep a guest's mask isolated from dead zones. The standard lead is nine seconds for enemy cards and eight for others.

[Director](../game/core/director.gd) charges one for a squall or fault, two for a Cutter, tide, festival or ghost, three for a push and zero for a volunteer. An unaffordable draw is skipped. The UK tests require enough budget for the authored cards, a warning at least seven seconds long and no early hit. Delayed links, duty windows, kit costs, alternative hazards and temporary masks can be combined in data. An entirely different forwarding protocol would still require simulation code.

## Seeds and replay

A first visit uses `1481 + 3517 × zero-based mission index`. The separate new-seed button chooses from 512 deals encoded as `17 + 3871 × index`. The director uses its own integer generator. Rendering, haptics and audio do not draw its numbers. Replays recreate the graph, reapply player orders at saved ticks and rebuild packets and queues. Selecting different sites before a warning can legitimately change its target.

Endless starts with maps 06–12. It advances three positions per shift, changes the weather index by 178 modulo 512 and raises the mail target by one after three completed shifts and again after six, capped at all but two letters. A loss ends the run. Replay the recorded deal from the first shift to compete with the local high score.

Each delivery earns 100 points. Add 50 for urgent mail and 25 for a rescue. Completing a shift awards 250 points plus 15 for each unused cell and resend. The next board starts at the previous total. Pause and choose **Save & exit** to pick up the same deal and shift from the title.
