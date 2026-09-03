# EventBus signals

Every cross-system signal is declared in `autoload/event_bus.gd`. EventBus holds
no state and no logic. Emitters are systems; listeners are screens and other
systems. Names are past-tense facts.

| Signal | Args | Emitted by | Listened by | When |
|---|---|---|---|---|
| `game_started` | `seed_value: int` | `main_menu.gd` (→ later a NewGameFlow) | office HUD, systems that seed themselves | New Game confirmed, `GameState` freshly seeded |
| `game_loaded` | `slot: StringName` | `main_menu.gd` (→ later SaveManager flow) | office HUD, systems | A save has been read into `GameState` |
| `returned_to_menu` | — | `game_placeholder.gd` (→ later office) | anything holding campaign-scoped state | Player left an active campaign |
| `phase_advanced` | `week: int, phase: int` | `TimeSystem.advance_phase` | `SaveManager` (autosave), `game_placeholder`; later HUD / EventSystem / OperationSystem | A phase boundary crossed (phase 0..5) |
| `week_advanced` | `week: int` | `TimeSystem.advance_phase` (on rollover) | `game_placeholder`; later HUD / appointment refresh | First phase of a new week, after AP refill |
| `scenario_ended` | `outcome_id: StringName` | `TimeSystem._end` (M2 stub; `EndingSystem` refines in M7) | `game_placeholder`; later ending screen | Week 7 completed, or `suspicion >= lose_suspicion` |
| `resources_changed` | `snapshot: Dictionary` | `Campaign.spend` / `Campaign.grant` / `TimeSystem._begin_week` | `top_bar`; later HUD widgets | coin / insight / action_points / credibility / suspicion changed |
| `appointments_changed` | — | `AppointmentSystem` (accept/reject/postpone) | `office` (tab count), `appointments_panel` (rebuild) | The player decided on a client |
| `reduced_motion_changed` | `enabled: bool` | settings screen (M9) | every screen running transitions | Accessibility toggle flipped |
| `informant_requested` | — | `Informant.interact` (M15b) | `game_root` (mounts the informant panel) | Player spoke to the street informant |
| `informant_intel_bought` | `prophecy_id: StringName` | `InformantSystem.buy_intel` (M15b) | `informant_panel`, `prophecies_panel` (rebuild) | A prophecy dossier was purchased |

> The table above is not exhaustive — the M11+ exploration/NPC signals are
> documented inline in `autoload/event_bus.gd`. `informant_requested` is a
> command-style signal (like `ledger_requested` / `build_prophecy_requested`):
> the UI shell, not a system, consumes it, and it changes no simulation rules.

## Conventions

- A screen **never** emits a signal that a system consumes to change rules.
  Screens call system methods directly; systems emit facts back out.
- If two milestones both need a new signal, add it here first, then to
  `EventBus`, then wire emitter and listener in the same milestone.
- Payloads are plain data (numbers, strings, dictionaries, `StringName`,
  resource *ids*), never live nodes.
