# Testing & export

## Running the suite

```
godot --headless res://tests/run_all.tscn
```

Exit code 0 = all passed, 1 = failures. Runs as a scene (not `--script`) so the
autoloads are live. Each suite is a `RefCounted` exposing `run() -> Array[String]`
(empty = pass). Add a suite by dropping it in `tests/` and listing it in
`tests/run_all.gd`.

| Suite | Covers (design doc §18 priorities in **bold**) |
|---|---|
| `test_foundations` | RNG determinism + snapshot/restore, Serializer, GameState & **save/load round-trip**, v1→v2 migration |
| `test_content` | ContentDB clean load, expected counts, **invalid id references detected** |
| `test_prophecy` | **scoring monotonicity**, **seeded resolution determinism** (incl. across a JSON round-trip), fixed RNG draw count, success rate tracks probability |
| `test_resources` | **atomic spend / no double-charge**, floors, Campaign.spend emits once |
| `test_time` | phase/week cadence, AP refill, **full run terminates with no soft-lock**, hard fail, resolution identical across a save boundary, autosave + reload |
| `test_appointments` | schedule, open_week idempotency, slot capacity, postpone/reject, re-offer rules, decision lock, save round-trip |
| `test_builder` | all 10 templates build+seal, **disallowed component rejected**, incomplete can't seal, due_week, appointment link, save round-trip |
| `test_operations` | spend once, no-op when unaffordable, delayed op schedule, every failure is a situation, evidence decay, evidence_level sum, save round-trip |
| `test_resolution` | due prophecy resolves at the right phase, **stats move by the report**, slot freed, exposure suspicion traces to evidence, **deterministic across a save**, full run resolves everything |
| `test_endgame` | **event gating / one-shot / cooldown**, choice effects+flags, forced ending, hire gated by desk, upgrade adds slots, wages, watcher effect, ending tiers, exposed/bankrupt, **auto-played run reaches a valid ending** |
| `test_save` | `.bak` recovery from a corrupt primary, corrupt-with-no-bak → empty, settings persist across reload, slot listing |
| `test_playthrough` | **capstone**: a full campaign driven through the real systems (DoD scenario), reproducible across a mid-run save, 15 seeds all reach a valid ending |
| `test_export_readiness` | main scene resolves, every `.tscn` and `data/*.tres` loads, ContentDB validates clean |

## UI smoke

`godot --headless res://tools/office_smoke.tscn` mounts the office, cycles every
tab, builds+seals a prophecy, runs it through resolution, opens the archive and
the pause menu — fails on any broken node path. UI at 1920×1080 and 1280×720 is
verified by screenshot (`tools/shot.tscn -- <office|builder|city|company|
resolution|archive|event|ending>`).

## Balance harness

`godot --headless res://tools/sim_harness.tscn` batch-resolves every template ×
confidence × operation-count and prints the verdict / net-coin / suspicion
distribution, flagging candidate dominant strategies. Run it after changing any
tuning number.

## Export

`export_presets.cfg` defines a **Windows Desktop** preset (`build/OracleInc.exe`,
embedded PCK, archive/tests/tools/docs excluded). Producing the binary needs the
4.7.2 export templates installed:

```
# in the editor: Editor → Manage Export Templates → Download and Install
# then:
godot --headless --export-debug "Windows Desktop" build/OracleInc.exe
```

The project itself is export-ready (`test_export_readiness` green; the export
only fails here because the templates are not installed on this machine).
