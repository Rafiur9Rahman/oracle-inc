# EventBus signals

Every cross-system signal is declared in `autoload/event_bus.gd`. EventBus holds
no state and no logic. Emitters are systems; listeners are screens and other
systems. Names are past-tense facts.

| Signal | Args | Emitted by | Listened by | When |
|---|---|---|---|---|
| `game_started` | `seed_value: int` | `main_menu.gd` (→ later a NewGameFlow) | office HUD, systems that seed themselves | New Game confirmed, `GameState` freshly seeded |
| `game_loaded` | `slot: StringName` | `main_menu.gd` (→ later SaveManager flow) | office HUD, systems | A save has been read into `GameState` |
| `returned_to_menu` | — | `game_placeholder.gd` (→ later office) | anything holding campaign-scoped state | Player left an active campaign |
| `phase_advanced` | `week: int, phase: int` | `TimeSystem` (M2) | HUD, EventSystem, OperationSystem, autosave | A phase boundary crossed (phase 0..5) |
| `week_advanced` | `week: int` | `TimeSystem` (M2) | HUD, appointment refresh | First phase of a new week |
| `scenario_ended` | `outcome_id: StringName` | `EndingSystem` (M7) | ending screen | Week 7 resolved, or a hard fail condition met |
| `resources_changed` | `snapshot: Dictionary` | `CompanyState` writer (M2) | top bar / HUD | Any of coin, insight, action_points, credibility, suspicion changed |
| `reduced_motion_changed` | `enabled: bool` | settings screen (M9) | every screen running transitions | Accessibility toggle flipped |

## Conventions

- A screen **never** emits a signal that a system consumes to change rules.
  Screens call system methods directly; systems emit facts back out.
- If two milestones both need a new signal, add it here first, then to
  `EventBus`, then wire emitter and listener in the same milestone.
- Payloads are plain data (numbers, strings, dictionaries, `StringName`,
  resource *ids*), never live nodes.
