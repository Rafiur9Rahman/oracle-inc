# Oracle Inc. — session handoff

_Last updated: Saturday 5 September 2026, 14:39_

## CURRENT HANDOFF — 2026-09-05 14:39 · M22 beginning-room focus

Per the user's direction, **all work outside the opening Oracle shop is paused.**
The previously completed `street_shopfronts_01` remains safely present in the
working tree as M21 chunk 1 of 7, but it is not the active task. The active work
is M22: make the starting room visually coherent and physically trustworthy.
Nothing in M21 or the older town systems was reverted.

| Commit | Milestone | What |
|---|---|---|
| `6a48812` | M16–M19 | town districts, atmosphere, world integrity, shop production art |
| `15cdc65` | M20a | field operation sites |
| `672325a` | M20b | full field-site set + opening hours |
| `7724912` | M20c | dossier snapshots, town rites, unreachable-temple fix |
| `78d1eaf` | M20d | balance sweep + named verdict thresholds |
| `11df9fe` | M20e | whole-room reachability, 2 map fixes, street chunk plan |
| `08dd7b2` | M20f | exposure reachability measured and guarded |

**What landed in the room.** The consultation desk's old 6×3 collision sealed
off its owner side, and the adjacent west fixture closed the only possible
route. The desk is now a 6×2 tabletop footprint at rows 5–6, cell `(7,4)` is a
clear west passage, and cell `(10,4)` / world `(168,72)` holds a newly generated
red owner chair. Its `Seat` interaction says “Sit at your desk”, faces the
Oracle down toward the client, and stands the player into the west lane.

Every `Seat` now also owns a small `StaticBody2D` base on dedicated physics
layer 6. The player's mask includes that layer, so the first waiting chair and
the desk chair block walking at their painted bases. Clients retain their old
world-only mask and still reserve/snap into the navigable seat cells. This
separates actor pathing from player furniture collision without duplicating the
room's navigation map.

The old full-width text tracker was replaced by a transparent, centred HUD row
matching the approved gameplay concept: a compact time plaque plus individual
coin, insight, action, credibility and suspicion icon chips. Values remain
live, code-native labels; the six original SVG icons are under `art/ui/hud/`.

**Evidence.** The chair layers pass exact 32×48 RGBA/alpha checks (43-colour
body, 17-colour foreground). `test_navigation` now proves the route reaches the
owner seat, the real player body hits a waiting chair, all three seats work,
and their prompt/facing contracts hold. `world_smoke` proves the chair art,
route, sit/stand flow and physical collision in the mounted game. All 20 suites
and world smoke are green. Live captures are archived as
`runtime_m22_shop_*.png` in the concept-art workspace.

**Room audit harness (M22, done).** `tools/room_audit.tscn` is the repeatable
room-only verification run. It starts the player at the shop's **normal spawn**
and drives the real `CharacterBody2D` with real input along nav routes — it does
not teleport during the staged sequence, because teleporting proves a position
is legal while walking proves it is *reachable*. That distinction is what the
M22 desk bug was. **50 checks, exit 0/1; six captures when run windowed.**

Stages: normal spawn -> walk to the owner chair (and assert the route never
crossed the tabletop) -> sit -> stand -> walk into the first waiting chair. Then
every `Interactable`/`Seat` in the room is audited against the three questions:
reachable, prompt present, and the real probe names *that* object from beside it.
Finally the two top-of-screen overlays are checked for collision.

**Overlay collision (fixed 5 Sep).** The concept tracker (y 8..62) and the M17
location card (y 58..118) were overlapping by 4 px at rest and 6.4 px mid-slide,
and since the card is declared after the HUD in `Overlays` it drew over the
tracker's chips on every room entry. The card's rest band moved to 72..132.
`room_audit` now asserts they never intersect, measuring the card's worst case —
its rest rect expanded upward by `SLIDE_OFFSET`, read from the constant. Note
the check must let the slide finish first: measuring mid-slide and then
expanding double-counts the offset and reports an overlap that is not there.

Two things it taught us, both worth keeping in mind:
- The seat's solid base is 14×10 inside a 16 px cell, so a 9×6 body legitimately
  slips past it along the top/bottom ~3 px of the row. That is furniture, not a
  wall — but a collision check must approach on the seat's centre line or it
  measures nothing.
- The owner-desk route threads a **one-cell corridor at x=7** with ~3.5 px
  clearance per side. Any scripted walk through it has to align precisely; a
  loose deadzone or a diagonal press jams on the corner.

**Next exact task.** Stay inside `oracle_shop`. The room's remaining item is
**dedicated Oracle seated frames** — a front pose for the new desk chair and a
side pose for the waiting chairs — which is **blocked on art**: M18's treatment
lowers an idle frame behind a chair-front mask, which reads well in context (see
`room_audit_03_seated_at_desk.png`) but is not bespoke seated animation. After
that, a furniture-base review at native scale. Do not resume Market Street until
the user explicitly moves focus out of the starting room.

## Where we are

**Milestones M0–M19 committed and pushed. M20's gameplay layer is complete
(field sites, town rites, dossier snapshots, balance instrumentation).**
Repo: <https://github.com/Rafiur9Rahman/oracle-inc> (private) · branch `master`.

- **M0–M10** — the full deterministic simulation backend (menu-driven originally,
  now headless): ContentDB, prophecy scoring + resolution, time/resources,
  appointments, prophecy builder, operations + evidence, weekly resolution
  breakdown, investigator chain, endings, versioned saves, settings, export
  preset. All pure/static systems on a `Campaign` object.
- **M11–M13** — the exploration layer: 320×180 SubViewport pixel pipeline with
  crisp UI overlays; `CharacterBody2D` player; `AStarGrid2D` shop navigation;
  the walkable oracle shop + back room; the ledger overlay (the old office
  management panels as an in-world menu); the client lifecycle FSM (a client
  walks in → waits → desk → consults → reacts to the sealed prophecy → leaves),
  persisted in `campaign.flags.npcs`.
- **M14** — the Lantern Market: a second walkable tiled location outside the
  shop, same nav standard, reached through the front door and back. Three
  examine-interactables plant story hooks (missing archivist, permit hearings).
- **M15a** — ambient street life: `AmbientNpc` (IDLE↔WALKING wander FSM, local
  RNG, walls-only collision, no save state) spawned into the Lantern Market by
  `MarketNpcSystem`; `Room.is_walkable()`; nearest-facing interaction pick
  (`Player.nearest_interactable`, replaces first-overlap).
- **M15b** — the street informant: a nameless `Informant` (Area2D) fixed in the
  Lantern Market sells a **prophecy dossier** (`InformantSystem`, `INTEL_COST`
  coin, one per prophecy, stored in `flags["dossiers"]`). `informant_panel`
  overlay lists eligible (sealed, unresolved) prophecies with buy buttons;
  `prophecies_panel` then shows a Difficulty/Exposure/odds block for bought
  prophecies. Not Orso — he stays a scheduled client. See `docs/ARCHITECTURE.md`
  §§"Ambient street life (M15a)" / "The street informant + prophecy dossiers".
- **M16–M17** — the approved shop and three town concepts are connected as
  playable static-background rooms, with hand-authored collision/navigation,
  ambient crowds, rain/lamp atmosphere, location cards and readable exits.
- **M18** — corrected the major art/collision mismatches, aligned the back-room
  transition with its visible door, and added reusable player/client seating in
  the shop. The real player body, seat occupancy and town route are covered by
  automated tests and the world smoke scene.
- **M19 shop environment complete** — all eight production-art chunks pass the
  frame, palette, alpha, layer, collision and live-capture gates documented in
  `docs/ART_DIRECTION.md` and `art/source/shop/asset_manifest.json`: cupboard,
  rain windows, notice/back-room wall, consultation desk, waiting nook,
  evidence/coin workstation, continuous floor/runner, and the final edge/light
  integration. Both chairs and every named shop interaction remain usable.
  Character-specific seated frames remain a separate open polish item.

- **M20 — field sites.** The town's first real gameplay hook. An operation can
  be run **in person** at the district that owns it, through the same
  `OperationSystem` the ledger uses — same coin, same action points, same
  success chance — but it leaves half the evidence
  (`FieldSiteSystem.IN_PERSON_EVIDENCE_SCALE`). Three sites are authored:
  `permit_office`→`bribe_official` (phases 0–3), `market_stalls`→
  `gather_information` (0–1), `square_notice_board`→`spread_rumour` (3–5).
  `forge_letter` stays ledger-only on purpose.
  **Hours are load-bearing:** travel costs no phase and no action points, so
  without them a site would beat the desk every time and the City tab would be
  dead weight. No phase has every site open, and a test asserts it. A shut site
  says "(closed)" in its world prompt and its panel names when it reopens.
  Adding a site is a row in `FieldSiteSystem.SITES` + a `FieldSite` node in the
  room scene, no new code. See `docs/ARCHITECTURE.md` §"Field sites (M20a)".

- **M20c — town rites + dossier snapshots.** The square and the temple now do
  something. A **rite** is the non-operation half of the town: no coin, no
  evidence, cannot fail, and it changes how the city *reads* the result rather
  than the odds. `temple_reading` (2 insight, 1 action) widens what counts as
  fulfilment; `square_proclamation` (1 action) amplifies credibility **and**
  suspicion from the verdict, so a proclaimed failure is worse than a quiet one.
  `ProphecySystem.resolve()` gained two defaulted parameters for this and
  `ResolutionReport` gained `notes`. The informant's dossier is now a reading
  frozen at purchase (it used to recompute live, so one buy gave permanently
  self-updating odds); he sells a fresh one once operations have moved the
  situation.
  **Also fixed a real pre-existing bug:** all 30 cells of the temple garden were
  walled off by M18's canal correction, so the old "Approach the temple" examine
  could never be read and an ambient NPC was spawning into a sealed pocket. The
  temple's garden footbridge is now a canal crossing.

> **Gotcha 2:** a GDScript *parse* error in a suite reads as a hang in the
> runner, not as a failure. If `run_all` stops responding, suspect a parse error
> first. `for step in [Vector2i.RIGHT, ...]` leaves `step` untyped, so a
> following `var n := c + step` will not compile — type the array.

**Test status:** 20 headless suites green (`res://tests/run_all.tscn`) +
`res://tools/world_smoke.tscn` green. M18 adds visual-solid regression points,
real `CharacterBody2D` collision, player sit/stand, occupancy and seated movement
locking to `test_navigation`, plus the live chair flow to the smoke route. M20
adds `test_field_sites` (both routes compared on one seed, delayed resolution,
save round-trip, pre-M20 save compatibility), permit-office reachability in
`test_navigation`, and the live field-site leg in the smoke route.

> **Gotcha:** new `class_name` scripts aren't visible to headless
> `run_all.tscn` until the class cache is rebuilt. After adding one, run
> `"$GODOT" --headless --editor --quit-after 200` once before the tests.

## Character art — DONE

The four AI concept walkcycles are wired in as in-game sprites:
`art/characters/{oracle,mara,rook,calyx}_sheet.png` (96×128, 3 cols × 4 rows =
down/left/right/up, col 1 idle). Regenerate with `tools/make_char_sheets.py`
from `D:\Programs\Oracle inc concept art\` (outside the repo). Still
placeholder-grade (mechanical downscale, not hand-pixelled).

## Environment/background art status

The concept folder also has environment art:
`oracle_shop_empty_concept_v01.png`, `town_market_street_concept_v01.png`,
`town_central_market_square_concept_v01.png`,
`town_civic_temple_quarter_concept_v01.png`, plus `TOWN_CONCEPT_NOTES_v01.md`.

The concepts are now wired as static prototype backgrounds (M16). M18 tightened
their physical alignment, but they still contain baked props, lighting and
weather. The M19 shop environment slice is now complete: the cupboard, rainy
windows, notice-board/back-room-door wall and consultation-desk chunks have
passed their grid, palette, alpha, layer, collision and in-engine gates. The
waiting nook has also passed, including two real seated-player/client captures.
The lower right-wall evidence/coin workstation is now approved too: both prompts
remain reachable, its console has art-aligned collision, and the corrected front
lip keeps the player readable. The continuous 320×144 floor/runner chunk is now
approved as well; it removes the remaining baked floor props and retires both
temporary copied-floor bridges without changing collision. The approved final
edge-depth and ambient-light pass now unifies cool rain spill and warm work areas
without changing gameplay. Reuse this pipeline on Market Street — but see
`tasklist.txt`: the Market Street rebuild is now sequenced *after* the town's
gameplay anchors (field sites, square/temple hooks), so the street gets painted
around anchors that are already proven in play rather than the other way round.
Do not call the remaining whole-room PNGs or generated source targets final
tiles or production art.

## Open follow-ups (not blocking)

- **Ambient NPC placeholder art** — three tinted Mara sheets read as "three
  Maras". Concept-art request logged: 1–2 generic townsfolk walkcycles + the
  cloaked informant, to `Oracle inc concept art/NPC_ASSET_NOTES_v01.md` spec.
  Drop-in via a `SHEETS`-style map when they land.
- **`IN_PERSON_EVIDENCE_SCALE` is unplayed.** 0.5 is a first guess. It has never
  been through a full seven-week scenario, and with the hours it is the main
  dial deciding whether field sites or the ledger dominate. Tune it after a
  playthrough; it is deliberately expressed in exactly one place.
- **Site hours are unplayed too.** The three `open_phases` tables were chosen so
  the routes trade against each other, not from playtest data. They sit in the
  same authored table as the evidence scale so both retune together.
- **Do not give `forge_letter` a field site** without re-running
  `tools/balance_sweep.tscn`. It is the only operation a site-using player still
  pays full evidence for, and it is the only reason such a player can be exposed
  at all: with a site, their peak trail drops to 0.485 against a 0.60 threshold
  and exposure becomes impossible. Enforced by a test, explained at the top of
  `FieldSiteSystem`.
- **Three measured balance problems, all pre-M20** (see CHANGE_LOG "M20d" and
  `tools/balance_sweep.tscn`): **exposure never fires** (0.1% of resolutions at
  best; needs evidence > `EXPOSURE_THRESHOLD` 0.60, the highest any strategy
  reaches is 0.53, so the game's central threat is dead content); **operations
  are coin-negative** (doing nothing ends richest, 95 coin vs 33), the same
  finding as the M1 sim work; and **endings never vary** (forgotten_street_teller
  in 200/200 runs for every strategy). All three need design calls, not code.
- **Rite numbers are unplayed** — `TEMPLE_INTERPRETIVE_AID` (0.25) and
  `SQUARE_PUBLICITY` (1.6) are first guesses, same caveat as the field-site
  numbers. All the town's tuning sits in authored tables so it retunes together.
- **Code-health #4/#5** from the M15 pre-review are still open (defensive
  nav-cell clear on despawn; `ClientActor._greeting` dead ternary + hardcoded
  Mara line). Neither was in M15 scope.
- Captain Orso Vale's loyal-informant-vs-smuggler arc (design doc §Characters)
  is untouched — a later dedicated milestone, not this nameless street contact.
- **Seated art is provisional** — M18 lowers the appropriate idle frame behind
  an exact chair-front mask, which reads correctly in context but is not a
  bespoke seated animation. M19 should normalize the existing front/side seated
  concepts into fixed runtime cells and create the missing Oracle seated poses.

## How to work here

- The user explicitly asked work to continue without waiting for milestone
  agreement. Still state the goal and acceptance criteria, use the smallest
  safe slice, run all tests, and report what changed.
- **Do not** restart the project, replace the architecture, or discard the
  prophecy / operation / evidence / event / ending / settings / save / testing
  systems. The M0–M10 simulation stays as the backend, untouched.
- **Do not** copy existing game assets or tilesets. Placeholder art until
  proven; original work only.
- Simulation systems (`scripts/systems/*`) never touch Control nodes.
- `GameState` is data only — everything round-trips through `to_dict()`/JSON.
- Content is `.tres` with `StringName` ids, validated by `ContentDB` on load.
- Deterministic seeded RNG via named sub-streams (`scripts/utilities/rng_streams.gd`).

## Commands

Godot 4.7.2 is not on PATH. The working console pair is:
`~/Desktop/Godot_v4.7.2-stable_win64_console.exe`

> **Trap:** `~/Downloads/Godot_v4.7.2-stable_win64.exe/` still contains a
> console wrapper, but its main binary was moved out on 2026-09-04. Running the
> old path fails with `Main executable ... not found`, which reads like a broken
> install rather than a moved file. Delete that folder or ignore it; the Desktop
> pair above is the live one. `CLAUDE.md` / `AGENTS.md` were pointing at the
> dead path until 2026-09-05.

```sh
GODOT=~/Desktop/Godot_v4.7.2-stable_win64_console.exe
"$GODOT" --headless --path . --import
"$GODOT" --headless --path . --editor --quit-after 200
"$GODOT" --headless --path . --scene res://tests/run_all.tscn
"$GODOT" --headless --path . --scene res://tools/world_smoke.tscn
"$GODOT" --headless --path . --scene res://tools/room_audit.tscn   # oracle shop only, checks (exit 0/1)
"$GODOT" --path . --scene res://tools/room_audit.tscn              # same + 5 captures to user://
"$GODOT" --headless --path . --scene res://tools/balance_sweep.tscn -- --seeds 200
"$GODOT" --headless --path . --scene res://tools/anchor_dump.tscn -- --location lantern_market
"$GODOT" --path . --scene res://tools/shot.tscn
```

Screenshots / saves: `~/AppData/Roaming/Godot/app_userdata/Oracle Inc/`

## Plugins installed this session

`claude plugin` marketplace `awesome-gamedev-agent-skills`
(`gamedev-skills/awesome-gamedev-agent-skills`), plus plugins `router` and
`godot` (Godot 4.7 skill set). Active from the next Claude Code launch — the
router should auto-load the relevant Godot skills when you start a task.

## Key files

| Area | File |
|---|---|
| Post-menu scene | `scripts/ui/game_root.gd` + `scenes/world/game_root.tscn` |
| Player | `scripts/player/player.gd` + `scenes/player/player.tscn` |
| Rooms | `scripts/world/room.gd` (nav), `oracle_shop.gd`, `back_room.gd`, `lantern_market.gd` |
| Client FSM | `scripts/world/client_actor.gd`, `scripts/systems/npc_schedule_system.gd` |
| Ambient NPCs | `scripts/world/ambient_npc.gd`, `scripts/systems/market_npc_system.gd` |
| Informant | `scripts/world/informant.gd`, `scripts/systems/informant_system.gd`, `scripts/ui/informant_panel.gd` |
| Field sites | `scripts/systems/field_site_system.gd` (catalogue + tuning), `scripts/world/field_site.gd`, `scripts/ui/field_site_panel.gd` |
| Town rites | `scripts/systems/town_rite_system.gd` (catalogue + tuning), `scripts/world/town_rite.gd`, `scripts/ui/town_rite_panel.gd` |
| Movement lock | `scripts/systems/exploration_system.gd` (static lock stack) |
| Ledger overlay | `scripts/ui/ledger_overlay.gd` + `scenes/shared/ledger_overlay.tscn` |
| Interactables / doors | `scripts/world/interactable.gd`, `door.gd` |
| Signals | `autoload/event_bus.gd` |
| Retired | `archive/retired_office/`, `archive/retired_greybox/` (`.gdignore`d) |
