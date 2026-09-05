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
| 16 | Static concept-map integration + connected town districts | done |
| 17 | Town atmosphere, location cards, and readable exits | done |
| 18 | Physical world integrity + usable seating | done |
| 19 | Layered production-art vertical slice (shop first) | done (shop) |
| 20 | Town actions tied to the prophecy loop | done |
| 21 | Market Street layered production-art rebuild | paused (1/7 approved) |
| 22 | Beginning-room access, physical chairs and concept-style HUD | done |
| 22b | Room audit harness + location card cleared off the tracker | done |
| 22c | Dedicated Oracle seated frames (front/side) | blocked on art |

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
  exterior parallel to `NPCScheduleSystem`. `populate(campaign, room)` is
  called from `game_root._load_location` for every location; it no-ops unless
  the room provides an `AmbientSpawns` node, then instances one `AmbientNpc`
  per marker. Idempotent (bails if the room already holds an `AmbientNpc`).
  Ambient NPCs are **not** saved — a load rebuilds the roster from that room's
  authored markers.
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

## Static concept-map integration (M16)

- `art/maps/` contains game-scale copies of the approved shop, Market Street,
  Central Square, and Civic/Temple Quarter concepts. Each location displays its
  image through a nearest-filtered `Sprite2D` behind the world actors.
- The concept images are presentation only. Scripts retain a separate 16×16
  navigation and collision grid, so actors never depend on pixels or image
  colours for gameplay. This makes the prototype reversible when a proper
  layered tileset replaces the static backgrounds.
- `lantern_market` remains the stable location id for Market Street, preserving
  the M14/M15 ambient-NPC and informant flows. It now connects east to
  `central_square`; the square connects north to `civic_temple_quarter`.
- `MarketNpcSystem` populates any exterior room that provides an
  `AmbientSpawns` container. Interior rooms simply omit the container.
- Collision approximates roofs, facades, stalls, the square's central basin,
  temple hedges, and the civic canal. It is hand-tuned to the concepts rather
  than derived from their pixels.
- `test_navigation` covers the new room spawns and landmark avoidance.
  `world_smoke` traverses the full shop → market → square → civic route and
  back, checking ambient populations along the way. `tools/shot.tscn` captures
  all four integrated locations for visual review.

This is intentionally a prototype art pass. Final production work still needs
separate ground, building, prop, collision, foreground/occlusion, and weather
layers on exact 16×16 tiles.

## Town atmosphere and wayfinding (M17)

- **`TownAtmosphere`** is a reusable, single-CanvasItem exterior presentation
  component instanced by Market Street, Central Square, and the Civic/Temple
  Quarter. It draws a deterministic local rain field and creates two subtle
  `PointLight2D` lamp glows per map. Its local RNG is seeded by location id and
  never touches campaign RNG. Reduced motion removes falling rain and freezes
  lamp flicker at its base energy.
- **Location cards** — `location_banner.tscn` is a responsive UI overlay below
  the HUD. `game_root` calls it once after each successful room load; it uses a
  short eased slide/fade, or an immediate timed card under reduced motion. The
  card is decorative (`mouse_filter = IGNORE`) and never holds a movement lock.
- **One display-name source** — `Room.display_name_for` owns authored names for
  the current locations and provides a humanised fallback for future ids. Both
  the location card and door prompts consume it, preventing label drift.
- **Readable exits** — doors remain walk-on transitions, but now also occupy
  interaction layer 4 and expose `get_prompt()` / `interact()`. Approaching a
  threshold shows `Travel to <destination>` and pressing interact enters early;
  a one-shot guard prevents duplicate transition events.
- `test_exploration` covers display names and destination prompts;
  `test_navigation` checks atmosphere coverage, rain population, and lamp
  configuration on all exterior maps; `world_smoke` verifies location-card and
  atmosphere state while traversing the playable town.

## Physical world integrity + usable seating (M18)

- **Art-aligned geometry** — the four integrated maps still use authored 16×16
  gameplay data, but the obvious solid regions now follow the painted footlines:
  the shop's north wall and consultation desk, Market Street's storefronts,
  the complete rim of the central basin, and all four rows of the civic canal.
  Doorways, the west bridge and the central avenue remain deliberately open.
- **One navigation/collision truth** — each room builds `AStarGrid2D` and its
  `StaticBody2D` shapes from the same solid-cell data. Tests cover both grid
  walkability and the real `Player` body colliding with the world; pathfinding
  success alone is no longer accepted as proof of physical collision.
- **Visible back-room route** — the shop/back-room transition and return spawn
  now align with the door painted into the north-east wall instead of an
  invisible exit in the east bookcase.
- **`Seat`** (`scripts/world/seat.gd`, `scenes/world/seat.tscn`) is a reusable
  layer-4 interaction with an authored sit point, facing, stand point and
  occupancy. The same room seat reservation prevents the player and a waiting
  client claiming one chair. Pressing interact sits; movement is disabled while
  occupied; pressing interact again stands at the safe authored exit.
- **Seated presentation** — the two visible waiting chairs are usable. A small
  foreground patch redraws each chair's front edge above the occupant, while
  `Player` and `ClientActor` lower their idle sprite and use the chair's facing.
  The consultation chair has the same foreground treatment for clients.
- **Interim-art boundary** — this foreground-mask technique is deliberately a
  prototype bridge. M19 replaces it with cleaned front/side seated character
  frames and properly separated ground, object and foreground art layers.
- **Verification** — `test_navigation` covers visual-solid regression points,
  real body collision, occupancy, sit/stand and seated movement lock.
  `world_smoke` performs the player chair flow inside the complete town route;
  `tools/shot.tscn` emits a dedicated `shot_shop_seated.png` visual check.

## Production-art vertical slice (M19 — shop environment complete)

M19 promotes one representative location—the Oracle shop—to the production art
pipeline before multiplying work across the town:

1. Lock a 16×16 grid, character scale, palette roles and light direction.
2. Separate ground, structure, furniture, foreground/occlusion and lighting.
3. Produce cleaned standing/walking and seated front/side character atlases,
   plus distinct generic townsfolk and informant art.
4. Validate collision, silhouettes and animation at the native 320×180 view.
5. Once approved, apply the same asset family and layer rules to Market Street,
   Central Square and the Civic/Temple Quarter.

The complete visual contract and per-chunk gates live in
`docs/ART_DIRECTION.md`; the machine-readable shop inventory lives in
`art/source/shop/asset_manifest.json`. The first target, `shop_cupboard_01`, is
now an approved runtime v1 chunk: a deterministic tool normalizes the saved
source into exact 80×96 body, foreground-rail and local-light layers. The scene
mounts those layers at `(16, 0)` behind actors, and both native-scale and live
collision captures have been reviewed. The rain-window bays are also approved
runtime v1: deterministic 160×96 rear-wall, window, curtain and rain/light
layers mounted at `(80, -32)`. The third notice-board, back-room-door and right
storage family is approved as four deterministic 128×96 layers at `(208, 0)`.
Its painted arch is locked to the working door at world `(280, 72)`, and both a
doorway capture and the complete transition smoke test cover that alignment.
The fourth consultation-desk family is approved as 128×96 body, chair-front and
local-light layers at `(112, 48)`. Its three visible tabletop groups retain the
ledger, crystal and appointment interaction anchors, while the actor-facing
foreground is intentionally restricted to the client-chair band. The fifth
waiting-nook family is approved as 112×112 ground, furniture, chair-front and
light layers at `(16, 80)`. Its horizontal chair layout now matches the two
existing `Seat` anchors and shares their occupancy rules. The sixth right-storage
family is approved as 64×128
ground, furniture, console-front and light layers at `(288, 64)`. The evidence
drawer and coin-box anchors still resolve to the painted props, and a new 2×2
console footprint joins the existing east-wall collision. The actor-facing mask
is restricted to its lowest eight-pixel lip after a broader live pass hid the
Oracle. The seventh floor family is approved as 320×144 plum-walnut floorboards
and a separate celestial runner at `(16,64)`. It covers the complete walkable
interior without replacing the room frame, permanently clears the baked prop
residue, and lets the waiting/storage ground layers return to rug/shadow-only
roles. The eighth and final family adds a room-sized edge-shade layer behind
actors and a static additive ambient-light layer above them, unifying cool rain
spill with the warm work areas without changing simulation state. The shop is
now the approved production-art vertical slice; Market Street is the next map
to adopt the same chunk, scale, depth, collision and capture contracts.

M19 also corrected the greybox-era shop interactions revealed by the player's
cupboard screenshot. The north-wall fixtures now extend to their painted bases,
and ledger, appointments, city-map and evidence probes sit on the visible
objects they describe rather than an unrelated cupboard.

## Beginning-room integrity (M22)

M22 keeps the whole task inside `oracle_shop`. The consultation desk's physical
footprint is the tabletop only: `Rect2i(8,5,6,2)`. Its owner-side row 4 stays
walkable, with cell `(7,4)` as the west access and cell `(10,4)` / world
`(168,72)` as `OracleDeskSeat`. That seat is a normal reusable `Seat`, but it is
not registered in the room's waiting-seat pool; the client scheduler therefore
still sees exactly two waiting seats and can never reserve the Oracle's chair.

Chair physics intentionally differs from chair navigation. Seat cells remain
open in `AStarGrid2D` because a client or seated player must occupy their centre.
Each `Seat` instead owns a 14×10 `StaticBody2D` base on physics layer 6
(`chairs`, bit 32). Only the player's movement mask includes this layer; clients
retain their walls-only mask and snap to seats through the occupancy API. This
prevents walk-through furniture without making a reserved chair unreachable.

The owner chair is an original 32×48 two-layer asset mounted at `(152,40)`.
`Body` sits behind the actor and desk, while its narrow foreground rail can
occlude only the lower seated pose. The shop asset manifest records its source,
normalizer, palette and live captures.

The shared top tracker remains a `Control` overlay and continues to read only
from `GameState`, but its presentation now mirrors the approved gameplay
concept: transparent full-width layout, centred compact row, one time plaque,
and five independently styled icon/value chips. SVG icon assets contain no game
state or interaction logic. Tooltips carry the stat names so the row stays
compact.

`test_navigation` covers owner-seat reachability, real player/chair physics and
all three seat contracts. `world_smoke` covers the mounted chair layers, live
route, prompt, sit and stand flow. Market Street M21 remains paused at one
approved chunk until the starting room's seated-art and overlay-polish tasks
are complete.

## Town gameplay integration (M20 — field sites landed)

M20 turns the stable spaces into gameplay: market intelligence, public
reaction in the square, civic influence and temple interpretation must spend
resources and visibly alter an active prophecy's later resolution.

### Field sites (M20a)

A **field site** is a place in the town where an operation can be run in person
instead of dispatched from the ledger's City tab. The point is a trade-off, not
a second button for the same thing:

| Route | Convenience | Evidence left |
|---|---|---|
| Ledger City tab | any operation, any phase, from the desk | full |
| Field site | the right district, during its hours | `IN_PERSON_EVIDENCE_SCALE` |

**Why hours exist.** Walking between rooms costs no phase and no action points.
Without opening hours a site would beat the desk every time, the City tab would
become dead weight, and the choice would be fake. Each site declares
`open_phases`, and no phase has every site open — a test asserts this directly.
`forge_letter` deliberately has no site: forging is private desk work, and it
keeps one operation exclusive to the ledger.

Same coin, same action points, same success chance, same RNG stream. Only the
size of the trail differs. That is the design brief's own sentence made
mechanical — *I said it would happen, now I must make it happen without anyone
discovering how* — and it is the first reason the town exists that is not
scenery.

**Ownership.**

- `FieldSiteSystem` (`scripts/systems/field_site_system.gd`) is pure logic on a
  `Campaign`. It holds the authored `SITES` catalogue and the single tuning
  constant `IN_PERSON_EVIDENCE_SCALE`. It never does the work itself: `can_run`
  and `run` delegate to `OperationSystem`, so a site can never disagree with the
  ledger about cost, duplicates, affordability or a finished scenario.
- `FieldSite` (`scripts/world/field_site.gd`) is an Area2D on layer 4 carrying
  only an authored `site_id`. The player's existing nearest-facing probe finds
  it like any `Interactable`. It emits `field_site_requested`.
- `field_site_panel` (`scripts/ui/field_site_panel.gd`) mounts from `game_root`,
  holds the `&"menu"` movement lock like the ledger and informant panels, and
  states the exposure discount in words so the player can see why walking here
  was worth it.

**The one backend change.** `OperationSystem.run()` gained a fourth parameter,
`evidence_scale := 1.0`. The default is exactly the old behaviour, so the ledger
path is unchanged; sites pass the lower scale. The scale is stored on the
`OperationInstance` rather than applied at launch, because an operation with
`duration_phases > 0` (bribe_official included) files its evidence phases later,
long after the launch call has returned. It round-trips through the save, and
`OperationInstance.from_dict` defaults it to 1.0 so pre-M20 saves load as the
full trail with no migration.

**Adding a site** is two steps and no new code: add a row to
`FieldSiteSystem.SITES`, and drop a `FieldSite` node into the matching room
scene with that `site_id`. `test_field_sites` validates every row in the
catalogue, so a site that names a nonexistent operation fails the suite.

**Authored sites.**

| Site | Operation | District | Open |
|---|---|---|---|
| `permit_office` | `bribe_official` | Civic/Temple Quarter | phases 0–3 (clerk's hours) |
| `market_stalls` | `gather_information` | Market Street | phases 0–1 (morning trade) |
| `square_notice_board` | `spread_rumour` | Central Square | phases 3–5 (evening crowd) |
| — | `forge_letter` | — | ledger only, by design |

`market_stalls` is kept distinct from the informant standing a few cells away:
the informant *sells a dossier* (a readout of a sealed prophecy's odds), the
stalls *run an operation* against it. The Market Street notice board stays a
plain examine — it carries the missing-archivist story hooks.

**Closed is not a dead end.** A shut site appends "(closed)" to its world prompt
so the player learns it from outside; its panel swaps in `shut_blurb`, names the
phases it reopens, and points at the ledger, which can do that job now at full
exposure. The panel rebuilds on `phase_advanced`.

### Town rites (M20c)

A **rite** is the other half of the town: the things you do to a sealed prophecy
that are *not* operations. A field site runs an `OperationDef` — coin, risk,
evidence. A rite is social: no coin, no evidence, cannot fail. It changes not
whether the prophecy comes true but how the city reads the result.

| Rite | Place | Cost | Effect |
|---|---|---|---|
| `temple_reading` | Civic/Temple Quarter, the temple | 2 insight, 1 action | Widens what counts as fulfilment (`TEMPLE_INTERPRETIVE_AID`): a near-miss reads as *interpretive*, a miss can read as *partial*. |
| `square_proclamation` | Central Square, the basin | 1 action | Amplifies the credibility **and** suspicion the verdict pays out (`SQUARE_PUBLICITY`). A proclaimed failure is worse than a quiet one. |

Neither touches the probability, so neither can buy a better roll — they change
the consequences, which is the honest lever for a company whose product is
public prediction. A test asserts the probability and the RNG draw order are
byte-identical with and without both rites.

`ProphecySystem.resolve()` gained `interpretive_aid` (default `0.0`) and
`publicity` (default `1.0`); `ResolutionSystem` passes them from
`TownRiteSystem` exactly as it already passes the evidence level. Both defaults
are the pre-M20 behaviour and neither draws from the RNG, so the determinism
contract is unchanged. `ResolutionReport.notes` carries the player-readable
explanation for influences that changed the outcome without moving the odds.

`TownRite` is deliberately a sibling of `FieldSite` rather than a `kind` on it:
folding rites into `FieldSite` would have meant an `OperationDef` that is not an
operation. The two panels are structurally similar; two instances is not yet a
pattern worth abstracting.

### The informant's dossier is a snapshot (M20c)

`flags["dossiers"]` is a map of prophecy id → `{week, phase, odds, difficulty,
exposure, ops}`. The reading is frozen at purchase, because the ledger used to
recompute `estimate` on every draw and one purchase bought permanently
self-updating odds. A reading whose recorded operation count no longer matches
the prophecy's is *stale*, and the informant will sell a fresh one — an exact,
deterministic test with no clocks. Pre-M20 saves stored a plain list; those
entries migrate in place, are marked legacy, and fall back to a live reading
rather than inventing a moment that was never recorded.

**Not yet done in M20:** site- and rite-specific art. All five town interaction
points sit on painted background props and are found by prompt rather than a
visual marker; that lands when the town gets the M19 chunk treatment.

## Market Street production art (M21 — 1 of 7 approved)

M21 applies the proven M19 shop pipeline to the town one gameplay-locked chunk
at a time. `art/source/street/anchors.json` is regenerated after every chunk;
it records both doors, all interactions, field sites, NPC homes, solid runs and
walkable cells from the live room. The seven exact footprints and acceptance
contracts live in `art/source/street/asset_manifest.json`.

The first approved chunk, `street_shopfronts_01`, replaces the north 30×7-cell
frontage with four 480×112 nearest-filtered layers: rear masonry, facade body,
actor-facing awnings and additive local light. It is a visual overlay on the
existing collision/navigation truth, not a second map definition. The working
Oracle threshold remains at `(200,104)` and is the only opening; the bakery
examine remains at `(384,104)`. `world_smoke` now verifies the layer contract,
texture dimensions, depth order, door alignment, bakery prompt and closed-wall
collision. Regenerating the anchor dump after integration produces no diff.

The next slice is the west covered stall at `(16,192)`. Its counter art must
preserve the `market_stalls` field-site at cell `(4,12)` and the clear approach
on row 11.
