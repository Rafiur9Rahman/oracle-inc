# Oracle Inc. — project map (0.1)

Godot 4.7, GDScript. A top-down town you explore; walk to the Oracle's stall and
consult her to run one prophecy. Ten customers, then an ending.

## Flow

```
title.tscn ──Begin──> world.tscn ──approach stall, press E/Space──>
    prophecy_overlay (instanced on top of the world)
        pick boldness -> pick action -> resolve -> Continue
            exposed / 10th customer ──> end.tscn ──Play again──> world.tscn
            otherwise ──> overlay closes, back to walking, next customer
```

## Files

| File | Role |
|---|---|
| `autoload/balance.gd` | **every tunable number** — odds, costs, payouts, thresholds, endings |
| `autoload/game_state.gd` | reputation / suspicion / wealth / round + `stats_changed` signal |
| `scripts/resolve.gd` | the weighted roll — pure function, no state |
| `data/customers.gd` | the 6 customer templates (same maths, different words) |
| `scripts/title.gd` | title screen → world |
| `scripts/world.gd` | town: tracks player-near-stall, opens/closes the overlay |
| `scripts/player.gd` | top-down movement (arrows or WASD) |
| `scripts/prophecy_overlay.gd` | one customer, the whole boldness/action/resolve UI |
| `scripts/end.gd` | ending screen |
| `scenes/*.tscn` | one per the above |
| `art/*.svg` | **placeholder** flat-vector art — replace freely, keep the filenames |

## Scene trees worth knowing

**world.tscn**
```
World (Node2D, y_sort on)          world.gd
├─ Ground / PathV / PathH          Polygon2D, z_index negative
├─ House1..4                       StaticBody2D (Sprite2D + CollisionShape2D)
├─ Fountain                        StaticBody2D
├─ Tree1..8                        Sprite2D (no collision)
├─ OracleStall                     Area2D  <- detects the player
│  ├─ OracleSprite / StallSprite   Sprite2D  (oracle drawn first = behind counter)
│  ├─ AreaCollision                CollisionShape2D (big circle = "in range")
│  └─ Blocker                      StaticBody2D (stops you walking through)
├─ Player                          CharacterBody2D + Sprite2D + Camera2D
└─ UI (CanvasLayer)
   ├─ WorldStats                   Label, top — live Rep/Susp/Gold/Customer
   └─ InteractHint                 Label, bottom — shown only when near the stall
```

**prophecy_overlay.tscn** — root `CanvasLayer` (layer 5) so it sits above the
world. Same boldness/action UI as before, plus `OraclePortrait` (oracle.svg) and
a dim background. All the interactive nodes use `%` unique names.

## Tuning / content — where you actually work

- Feel of the core decision → `autoload/balance.gd`
- Customer flavour text → `data/customers.gd` (add rows freely, nothing else cares)
- Town layout → open `world.tscn`, drag nodes. Collision shapes are separate from
  the sprites, so if art changes size, resize the `CollisionShape2D` to match.
- Real art → drop replacements in `art/` with the same filenames; Godot reimports.

## Known placeholder-ness

- Art is hand-drawn SVG, flat style. Fine to test the game; not shipping art.
- Every customer is mechanically identical (only words differ) — intended for 0.1.
- No day/night, no NPCs walking, no reason to explore yet beyond reaching the
  stall. The town exists so the prophecy loop has a place to live.
