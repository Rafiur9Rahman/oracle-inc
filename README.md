# Oracle Inc.

A 2D game about running a fortune-telling company in a fantasy city — sell
structured prophecies, then secretly manipulate people and events until your
predictions come true. Every prophecy is a contract: the more specific and
unlikely it is, the more it pays, but the harder and more dangerous it is to
fulfil, and the more evidence you leave behind.

**Godot 4.7.x · typed GDScript · GL Compatibility · Windows/Steam target.**

## Current state

Top-down GBA-style pixel exploration (the player walks the shop and city;
clients physically arrive and queue) running on top of a complete deterministic
simulation backend.

Milestones M0–M18 complete:

- **M0–M10** — the full simulation: content DB, deterministic prophecy scoring
  and resolution, time/resources, appointments, prophecy builder, operations +
  evidence, weekly resolution breakdown, investigator chain, endings, versioned
  saves, settings, export preset.
- **M11–M13** — the exploration layer: 320×180 SubViewport pixel pipeline with
  crisp UI overlays, `CharacterBody2D` player, `AStarGrid2D` shop navigation,
  the walkable oracle shop + back room, the ledger overlay (management panels as
  an in-world menu), and the client lifecycle (a client walks in, is read for,
  reacts to her sealed prophecy, and leaves).
- **M14** — the Lantern Market: a second walkable tiled location outside the
  shop, same navigation standard, reached through the front door and back.
- **M15** — ambient market NPCs and a street informant who sells prophecy
  dossiers.
- **M16** — the approved shop and town concepts integrated as static prototype
  backgrounds, with connected Market Street, Central Square, and Civic/Temple
  Quarter rooms using hand-tuned collision and navigation grids.
- **M17** — animated town atmosphere, readable exits and location cards.
- **M18** — art-aligned world collision, a correctly positioned shop/back-room
  door, and usable waiting chairs for the player and seated clients.

## Layout

```
autoload/     single-responsibility singletons (EventBus, GameState, SaveManager, Settings, Fx, AudioManager)
scripts/
  models/     serialisable state classes
  systems/    simulation — pure, never touch Control nodes
  world/      exploration: rooms, doors, interactables, client actors, navigation
  ui/         one script per screen
  utilities/  RNG streams, serializer
scenes/       boot, menu, world, player, npcs, shared overlays
data/         .tres content (clients, prophecies, operations, events, scenario) + theme + tilesets
art/          placeholder pixel art (characters, tiles)
tests/        headless test suites + run_all.tscn
tools/        sim harness, world smoke test, screenshot tool, asset scripts
docs/         ARCHITECTURE.md (milestone tracker + rules), design doc, concept art
```

`Oracle_Inc_Complete_Game_Design.md` is the design source of truth.
`docs/ARCHITECTURE.md` tracks how the code is organised and why.

## Running

Open the project in Godot 4.7.x, or headless:

```sh
# full test suite (exit 0 = all pass)
godot --headless res://tests/run_all.tscn

# exploration smoke test (movement / collision / doors / clients)
godot --headless res://tools/world_smoke.tscn
```

## Notes on assets

All art in `art/` remains prototype-grade. Character sheets are mechanically
downscaled from AI concept walkcycles (see `tools/make_char_sheets.py`). The
integrated `art/maps/*.png` images are static concept backgrounds with separate
invisible collision/nav; they are a visual prototype, not a substitute for the
final layered 16×16 tileset pass. M19 will rebuild the Oracle shop as the first
production-layered visual target before the same pipeline is applied town-wide.
