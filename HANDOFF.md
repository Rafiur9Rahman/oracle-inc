# Oracle Inc. — session handoff

_Last updated: 2026-09-03_

## Where we are

**Milestones M0–M14 complete, committed, and pushed.**
Repo: <https://github.com/Rafiur9Rahman/oracle-inc> (private) · branch `master` · HEAD = `M14: the Lantern Market`.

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

**Test status:** 17 headless suites green (`res://tests/run_all.tscn`) +
`res://tools/world_smoke.tscn` green.

## Character art — DONE

The four AI concept walkcycles are wired in as in-game sprites:
`art/characters/{oracle,mara,rook,calyx}_sheet.png` (96×128, 3 cols × 4 rows =
down/left/right/up, col 1 idle). Regenerate with `tools/make_char_sheets.py`
from `D:\Programs\Oracle inc concept art\` (outside the repo). Still
placeholder-grade (mechanical downscale, not hand-pixelled).

## OPEN DECISION — environment/background art

The concept folder also has environment art:
`oracle_shop_empty_concept_v01.png`, `town_market_street_concept_v01.png`,
`town_central_market_square_concept_v01.png`,
`town_civic_temple_quarter_concept_v01.png`, plus `TOWN_CONCEPT_NOTES_v01.md`.

**These are NOT wired in.** The shop and market use placeholder SVG tile atlases.
The notes explicitly say the concepts are mood/layout references, not tilemaps,
and shouldn't be imported directly. Options discussed:
- A: use each concept as a static background `Sprite2D` with the existing
  collision/nav hand-tuned to match (fast, throwaway before a real tileset).
- B: full 16×16 layered tileset pass (real pixel-art work, days).
- C: keep greyboxing, defer all art to one dedicated pass.

**The user said "wait, don't do anything yet" on this.** Do not touch the
environment art or start an art pass until they choose.

## Candidate next work (M15) — not started

Populate the Lantern Market: a lightweight ambient NPC (standing/wandering,
distinct from the appointment-driven `ClientActor`) and an informant who trades
a rumour for a lead — the first wiring of the world into the intel side of the
loop. Confirm scope with the user before building.

## How to work here

- **Stop for review after each milestone.** State goal + acceptance criteria,
  implement the smallest slice, run the existing tests + new movement/nav
  tests, report what changed, then stop. (The earlier "keep going after each
  step" was overridden by the M11–M13 brief.)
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

Godot 4.7.2 is not on PATH:
`~/Downloads/Godot_v4.7.2-stable_win64.exe/Godot_v4.7.2-stable_win64_console.exe`

```sh
GODOT=~/Downloads/Godot_v4.7.2-stable_win64.exe/Godot_v4.7.2-stable_win64_console.exe
"$GODOT" --headless --import                       # after adding/changing assets
"$GODOT" --headless res://tests/run_all.tscn        # 17 suites, exit 0 = pass
"$GODOT" --headless res://tools/world_smoke.tscn    # movement / doors / clients
"$GODOT" res://tools/shot.tscn                      # windowed shop+market screenshots -> user://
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
| Movement lock | `scripts/systems/exploration_system.gd` (static lock stack) |
| Ledger overlay | `scripts/ui/ledger_overlay.gd` + `scenes/shared/ledger_overlay.tscn` |
| Interactables / doors | `scripts/world/interactable.gd`, `door.gd` |
| Signals | `autoload/event_bus.gd` |
| Retired | `archive/retired_office/`, `archive/retired_greybox/` (`.gdignore`d) |
