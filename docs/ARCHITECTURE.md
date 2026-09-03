# Oracle Inc. — architecture

Built against `Oracle_Inc_Complete_Game_Design.md` (§18). Concept art in
`docs/concept/`. This doc tracks how the code is organised and why. Update it as
milestones land.

**Presentation (from M11):** top-down GBA-style pixel-art exploration — the
player walks the shop and city — with the M0–M10 simulation as the backend.
The menu-driven `office.tscn` is being replaced by a walkable world + a ledger
overlay hosting the same panels. All `scripts/systems/*` stay unchanged.

## Engine

- Godot **4.7.x**, typed GDScript.
- Renderer: **GL Compatibility** (broad hardware, Steam Deck, fine for 2D +
  Light2D candlelight later).
- Design resolution **1920×1080**, tested minimum **1280×720**, `canvas_items`
  stretch / `keep` aspect.

## Folder layout

```
autoload/            few, single-responsibility singletons
  event_bus.gd       signal declarations only — no state, no logic
  game_state.gd      mutable campaign state — DATA ONLY, JSON round-trippable
  save_manager.gd    versioned atomic saves + migration hook
scripts/
  models/            Resource + serialisable state classes  (M1+)
  systems/           simulation — pure of Control nodes      (M1+)
  ui/                screen scripts (one per scene)
  utilities/         RngStreams, Serializer, helpers
scenes/
  boot/ main_menu/ shared/    (office/ appointment/ ... arrive per milestone)
data/
  theme/             oracle_theme.tres (project-wide default)
  clients/ prophecies/ operations/ events/ scenario/   .tres content  (M1+)
tests/               headless test suites + run_all.tscn
docs/                this file, SIGNALS.md
archive/toy_prototype/   the pre-design prototype (also git tag `toy-prototype`);
                         carries a .gdignore so the editor skips it
```

## Rules (from the design brief)

1. **Simulation never touches Control nodes.** Systems in `scripts/systems/`
   operate on model/state objects and return results. Screens read state and
   render; they call systems, never the reverse.
2. **`GameState` is a bag of data**, not a god object. No resolution logic, no
   ending logic. Everything it holds survives `to_dict()` → JSON → `from_dict()`.
3. **Content is data.** Clients, operations, prophecy components and events are
   `.tres` Resources with stable `StringName` ids. Adding content = adding a
   file. `ContentDB` (M1) validates every id reference on load and fails loudly.
4. **Few autoloads.** Today: `EventBus`, `GameState`, `SaveManager`.
   `AudioManager` arrives at M9; a scene router only if transitions get messy.
5. **Signals are deliberate.** All cross-system signals are declared in
   `EventBus` and documented in `SIGNALS.md` with emitter + listeners. Names are
   past-tense facts.

## Determinism & RNG

- One **master seed** per campaign (`GameState.seed_value`).
- `RngStreams` (`scripts/utilities/rng_streams.gd`) hands out **named
  sub-streams** (`&"prophecy"`, `&"events"`, `&"resolution"`, …). Each system
  draws from its own stream in a fixed order. Adding a stream later does not
  shift any existing stream's sequence, so pre-existing saves stay reproducible.
- Saves store each stream's `seed` **and** `state`, as **decimal strings** —
  `RandomNumberGenerator.state` is a uint64 and JSON numbers (float64) cannot
  hold it losslessly.
- `hash()` is used to derive a stream seed from `master_seed + name`. It is
  stable within an engine build; loaded games restore `state` directly and never
  re-derive, so a hash change across engine versions cannot corrupt a save.

## Save flow

`GameState.to_dict()` → `Serializer.to_primitive()` → `JSON.stringify` →
`<slot>.json.tmp` → replace `<slot>.json`.

- `schema_version` (`GameState.SCHEMA_VERSION`), `game_version`, `seed` and a
  timestamp wrap the campaign payload.
- `SaveManager.migrate(campaign, from_version)` is the single migration entry
  point. No-op today; every future schema bump adds a branch.
- 3 rotating autosaves (`autosave_1..3`) + a `manual` slot. Autosave-at-
  phase-start is wired in M2/M8.
- Atomicity is temp-file + replace. Windows can't rename onto an existing file,
  so the target is removed first — M8 hardens this with a `.bak` generation.

## Content model (M1)

Static content is authored as `.tres` `ContentLibrary` files (one per category,
inline sub-resources), loaded by `ContentDB` from a fixed path list — no
directory scanning, so it is export-safe. Adding an entry = editing a `.tres`;
adding a category = one line in `ContentDB.LIBRARIES`.

- `ContentDB.ensure_loaded()` at boot; `ContentDB.errors` lists every broken
  cross-reference (offending id + field + file). The game surfaces these instead
  of hitting a null later.
- Definition classes: `OutcomeDef`, `SubjectDef`, `DeadlineDef`, `ConditionDef`,
  `SymbolDef`, `ConfidenceDef`, `ProphecyTemplateDef`, `ClientDef`,
  `OperationDef`, `EventDef`, `ScenarioDef`. `ClientDef` / `OperationDef` /
  `EventDef` are stubs filled out in M3 / M5 / M7.
- The 10 supported prophecy combinations are concrete `ProphecyTemplateDef`
  rows (fixed subject + outcome; player picks deadline / condition / symbol /
  confidence within the template's permitted pools).

## Prophecy system (M1)

`ProphecySystem` is static and pure (no nodes, no autoloads, no global RNG).

- `score(instance, world) -> ProphecyQualities` — the seven qualities.
- `resolve(instance, world, rng) -> ResolutionReport` — **consumes exactly
  `RNG_DRAWS` (4) values from `rng` in a fixed order before any branch**, so the
  verdict never changes how far the stream advances. Same instance + world + rng
  state ⇒ identical `ResolutionReport.to_dict()`.
- `ResolutionReport.factors` is the ordered causal breakdown; `readable()`
  renders it for a player.
- `tools/sim_harness.tscn` batch-resolves every template × confidence × op-count
  and prints the verdict/coin/suspicion distribution — run it after any tuning
  change to `balance`-relevant numbers.

## Campaign, time & resources (M2)

- **`Campaign`** (`scripts/models/campaign.gd`) is the entire mutable playthrough
  state and the thing the save file *is*: week/phase, `CompanyState`, the
  prophecy list, `outcome_bias`, `flags`, and the `RngStreams`. `to_dict()` /
  `from_dict()` round-trip it losslessly (RNG stream states included).
  `world_view()` builds a transient `WorldState` for scoring — it is never
  stored, so company stats can't drift out of sync with it.
- **`GameState`** now holds one live `Campaign` plus metadata. Still data-only.
- **`CompanyState`** — the resource ledger. `spend(coin, ap)` is atomic (both or
  neither); coin may go negative (debt), the rest floor at 0. Mutate through
  `Campaign.spend()` / `Campaign.grant()` so `EventBus.resources_changed` fires.
- **`TimeSystem`** (`scripts/systems/time_system.gd`) — static, pure logic on a
  `Campaign`. `advance_phase()` walks the 6 phases (§4), rolls the week over
  (refilling action points), ends the scenario after week 7
  (`ending_id = scenario_complete`) or immediately on `suspicion >= lose_suspicion`
  (`exposed_fraud`). No-op once `campaign.ended`. Real ending evaluation is M7.
- **Autosave**: `SaveManager` listens for `phase_advanced` and writes a rotating
  autosave for any active, non-ended campaign. Schema is **v2**; `migrate()`
  steps a save up one version at a time and has a working `_migrate_1_to_2`.

## UI shell & appointments (M3)

- **`scenes/office/office.tscn`** — the game's home screen: a `top_bar`
  (date/phase · resources · stats, reads `GameState.campaign`, refreshes on
  EventBus), a `%ContextArea` that swaps panels, five toggle-button ledger tabs,
  and the advance-phase control. New Game / Continue route here; opening it with
  no campaign bounces to the menu.
- Only **Appointments** is a real panel; the other four instance
  `placeholder_panel` (clearly badged, names the milestone they arrive in).
- **`AppointmentSystem`** (static, pure) — `open_week()` (idempotent) makes sure
  every scheduled + postponed client has a pending `Appointment`; `accept()`
  respects `capacity()` (office tier — market stall = 1 slot); `reject()` /
  `postpone()` don't consume slots; `decisions_open()` closes them once the
  phase passes APPOINTMENTS. Emits `EventBus.appointments_changed`; UI rebuilds.
- **`OfficeTierDef`** content (`data/office/office_tiers.tres`) — `market_stall`
  (start) and `back_room_parlour` (the M7 upgrade). `Campaign.office_tier`.
- Reusable greybox components in `scenes/shared/`: `top_bar`, `portrait`
  (initials on a name-hashed colour), `placeholder_panel`.
- UI integration smoke: `tools/office_smoke.tscn` mounts the office headless,
  switches every tab, accepts a client, advances a phase — fails on any broken
  node path or wiring.

## Testing

- Plain headless suites, no plugin. `RefCounted` scripts exposing
  `run() -> Array[String]` (empty = pass).
- Run: `godot --headless res://tests/run_all.tscn` (exit 0/1). Runs as a scene
  so autoloads are live (they are **not** available under `--script`).

## Milestone tracker

| M | Title | Status |
|---|---|---|
| 0 | Foundations & repo hygiene | done |
| 1 | Data models + simulation harness | done |
| 2 | Time, resources, deterministic state | done |
| 3 | Client appointment flow | done |
| 4 | Prophecy builder + scoring UI | done |
| 5 | Operations + evidence | done |
| 6 | Resolution breakdown | done |
| 7 | Investigator chain, Watcher, upgrade, endings | done |
| 8 | Save/load, settings, menus | done |
| 9 | Visual polish, audio hooks, accessibility | done |
| 10 | Tests + export | done |
| 11 | Exploration foundation (top-down world) | done |
| 12 | Walkable oracle shop + ledger overlay | done |
| 13 | Client lifecycle (Mara Venn end to end) | done |
| 14 | The Lantern Market — second walkable location | done |
| 15a | Ambient street life + nearest-facing interaction pick | done |
| 15b | The street informant + prophecy dossiers | done |

## Exploration layer (M11)

The M0–M10 simulation is untouched. On top of it:

- **Pixel pipeline** — the world renders into a 320×180 `SubViewport`
  (`snap_2d_*`, nearest filter) inside `game_root.tscn`, integer-scaled and
  centred by `_fit_stage()`. UI overlays render crisp at window resolution on a
  sibling `CanvasLayer`. `main_menu` / `ending_screen` / `pause_menu` now route
  to `game_root.tscn` (the menu-driven `office.tscn` is orphaned, retired in M12).
- **`scenes/player/player.tscn`** — `CharacterBody2D`, free movement with
  four-direction facing, `Sprite2D` walk sheet (`art/characters/oracle_sheet.png`,
  3 cols × 4 rows — row order down/left/right/up, col 1 = idle), an `Area2D`
  probe that finds the interactable it faces. Frozen whenever
  `ExplorationSystem.is_locked()`.
- **`art/characters/{oracle,mara,rook,calyx}_sheet.png`** — 96×128 walk sheets
  (32×32 cells) downscaled from the AI concept walkcycles in
  `Oracle inc concept art/` via `tools/make_char_sheets.py` (LANCZOS, alpha
  hardened, feet aligned to a common baseline). `ClientActor.SHEETS` maps a
  client id to its sheet; unmapped clients fall back to the tinted Mara sheet.
  These are still cleanup-pass placeholders, not final hand-pixelled atlases.
- **`ExplorationSystem`** (static, like ContentDB) — a movement-lock **stack**
  (tags: dialogue / menu / cutscene / transition / event) and the current
  location id. `force_unlock()` is the safety net; `test_exploration` asserts
  control is always restored.
- **`scripts/world/`** — `room.gd` (camera bounds + named `SpawnPoint`s),
  `door.gd` (walk-on → `EventBus.door_entered` → `game_root` swaps location with
  a reduced-motion-aware fade), `interactable.gd` (`get_prompt()` + `interact()`;
  M11 shows a dialogue line, M12 routes to the real panels).
- **`dialogue_box`** (parchment, bottom) holds a `&"dialogue"` lock while open.
- Input: `move_*` + `interact` registered at runtime in `Settings`
  (keyboard + gamepad), so `project.godot` stays free of `InputEvent`
  serialisation.
- Greybox rooms (`shop_greybox`, `street_greybox`) were primitive-collision
  placeholders; superseded by the `TileMapLayer` shop + back room (M12) and the
  Lantern Market (M14), and retired to `archive/retired_greybox/`.
- `tools/world_smoke.tscn` drives movement / collision / door / interaction
  headless.

## The Lantern Market (M14)

- **`scenes/locations/lantern_market.tscn`** + **`scripts/world/lantern_market.gd`**
  (`extends Room`) — the walkable street outside the shop, built to the same
  standard as `oracle_shop`: a 26×16 tile grid painted from a generated `_solid`
  map (buildings along the top, three market stalls, lamp posts and planters, a
  4-wide gap in the bottom wall for the shop entrance), per-cell wall collision,
  `AStarGrid2D` nav, named `SpawnPoint`s. `bounds` is 416×256 so the camera
  scrolls. Ambient townsfolk arrive in M15a (below); the informant in M15b.
- **`art/tiles/street_atlas.svg`** + **`data/tilesets/street_tileset.tres`** —
  placeholder exterior tileset, same 4×3 / 16px layout convention as the shop
  atlas (cobbles, building face/cap, stall counter, crate, barrel, lamp,
  planter, shop door).
- Travel: the shop's street door now targets `lantern_market` / `from_shop`;
  the market's bottom-gap door targets `oracle_shop` / `from_street`.
  `game_root.LOCATIONS` gains `lantern_market` and drops `street_greybox`.
- Three examine-interactables (produce stall, market notice board, lamp post)
  use `Interactable` with `lines` only — no ledger route — so they surface
  world flavour and story hooks (the missing archivist, the permit hearings)
  through the dialogue box.
- Tests: `test_navigation` gains a market case (route around a stall);
  `world_smoke` gains `_test_market_round_trip` (shop → market → read the
  notice board → back to the shop).

## Ambient street life (M15a)

- **`scripts/world/ambient_npc.gd`** + **`scenes/npcs/ambient_npc.tscn`**
  (`AmbientNpc`, `extends CharacterBody2D`) — a nameless market-goer. Two-state
  FSM (IDLE ↔ WALKING): idle a random `IDLE_MIN..IDLE_MAX` seconds, then stroll
  to a random walkable cell within `WANDER_RADIUS` of a home anchor, following an
  `AStarGrid2D` path via `Room.nav_path`. Collision layer 16 / mask 1 — walls
  only, never blocks the player (same contract as `ClientActor`). Not
  interactable, holds **no** campaign state.
  - **Determinism:** wander draws from a *local* `RandomNumberGenerator` seeded
    in `setup()` (`MarketNpcSystem._seed_for`), never `campaign.rng` — the sim's
    determinism contract must not depend on background-NPC step counts.
  - Placeholder art: tints the Mara sheet (low saturation, varied value) like
    `ClientActor`'s unmapped-client fallback. Generic-townsfolk walkcycles are a
    concept-art request (see `Oracle inc concept art/NPC_ASSET_NOTES_v01.md`).
- **`scripts/systems/market_npc_system.gd`** (`MarketNpcSystem`) — the
  market-side parallel to `NPCScheduleSystem`. `populate(campaign, room)` is
  called from `game_root._load_location` for every location; it no-ops unless
  `room.location_id == &"lantern_market"`, then instances one `AmbientNpc` per
  marker under the room's `AmbientSpawns` node. Idempotent (bails if the room
  already holds an `AmbientNpc`). Ambient NPCs are **not** saved — a load simply
  rebuilds the roster from `lantern_market.gd`'s `AMBIENT_HOMES`.
- **`Room.is_walkable(cell)`** — new helper: inside the nav region and not solid
  (static + temp). Used by the wander target picker.
- **Nearest-facing interaction pick** — `Player.nearest_interactable(probe_pos,
  areas)` (static, pure) replaces `_refresh_target`'s first-overlap scan: of the
  interactables overlapping the probe, the one closest to the probe point wins,
  so clustered objects (informant + examinables, M15b) disambiguate by where the
  player is looking. `player.gd` gains `class_name Player`.
- Tests: `test_navigation` gains `_interaction_pick_prefers_the_nearest` (pure)
  and `_ambient_npcs_wander_and_stay_walkable` (spawns the crowd, 600 physics
  frames, asserts every NPC stays on a walkable cell and at least one strolls,
  and that re-`populate` does not duplicate). `world_smoke` gains
  `_test_market_ambient` (crowd present, stays on the street, never walls off
  the player).

## The street informant + prophecy dossiers (M15b)

The first wiring of the walkable world into the prophecy/intel loop.

- **`scripts/world/informant.gd`** + **`scenes/npcs/informant.tscn`**
  (`Informant`, `extends Area2D`, layer 4) — a nameless cloaked informant fixed
  at `lantern_market.gd`'s `INFORMANT_CELL`. `get_prompt()` / `interact()` like
  any `Interactable`; `interact()` just emits `EventBus.informant_requested`.
  **Deliberately not Captain Orso Vale** — he is a scheduled *client* in
  `data/scenario/lantern_market.tres` (weeks 2/3/6) and cannot also stand here.
- **`scripts/systems/informant_system.gd`** (`InformantSystem`) — pure logic on a
  `Campaign`. `eligible_prophecies` = sealed + unresolved. `can_buy` /
  `buy_intel(campaign, prophecy_id)` spend `INTEL_COST` coin (named const) via
  `campaign.spend`, append the id to `flags["dossiers"]` (a plain string list,
  save-native), and emit `informant_intel_bought`. One dossier per prophecy.
- **`scripts/ui/informant_panel.gd`** + **`scenes/dialogue/informant_panel.tscn`**
  — a `CanvasLayer` overlay (parchment, like `event_dialog`) that holds a
  `&"menu"` movement lock while open and frees it on close/Esc. Lists the
  eligible prophecies with a per-row "Buy the word (N coin)" button (disabled +
  tooltip when `can_buy` fails); rebuilds on `informant_intel_bought` /
  `resources_changed`. `game_root` mounts it on `informant_requested`, tracked in
  `_informant_panel` the same way as `_ledger`.
- **Dossier readout** — `prophecies_panel.gd._add_dossier` renders, for a
  prophecy in `flags["dossiers"]`, a violet block under the row: Difficulty band
  + Exposure band (from `ProphecyBuilder.reading`, so the banding matches the
  builder) + live `ProphecySystem.estimate` odds. This is data the Prophecies
  tab otherwise drops after sealing; the pre-seal builder reading is unchanged.
- **Signals** — `EventBus.informant_requested` (command, mirrors
  `ledger_requested`) and `informant_intel_bought(prophecy_id)` (fact).
- Tests: `test_informant.gd` (new, in `run_all` — eligibility, cost,
  once-per-prophecy, broke, resolved-excluded, save round-trip); `world_smoke`
  gains `_test_informant` (seal → talk → panel locks → buy → dossier recorded →
  close unlocks).
