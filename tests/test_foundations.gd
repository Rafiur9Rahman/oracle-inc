extends RefCounted
## M0 foundations: deterministic RNG streams, the serializer, GameState
## round-trip, and SaveManager write/read.

var failures: Array[String] = []

func run() -> Array[String]:
	failures.clear()
	_rng_determinism()
	_rng_snapshot_restore()
	_rng_json_roundtrip()
	_serializer()
	_game_state_roundtrip()
	_save_manager_roundtrip()
	_save_manager_missing()
	return failures

func _check(cond: bool, msg: String) -> void:
	if not cond:
		failures.append(msg)

# --- RNG ---------------------------------------------------------------

func _rng_determinism() -> void:
	var a := RngStreams.new(12345)
	var b := RngStreams.new(12345)
	var seq_a: Array = []
	var seq_b: Array = []
	for i in 20:
		seq_a.append(a.stream(&"prophecy").randi())
		seq_b.append(b.stream(&"prophecy").randi())
	_check(seq_a == seq_b, "same master seed produced different sequences")

	var c := RngStreams.new(99999)
	var seq_c: Array = []
	for i in 20:
		seq_c.append(c.stream(&"prophecy").randi())
	_check(seq_a != seq_c, "different master seeds produced identical sequences")

	# Drawing from one stream must not disturb another (order-independence).
	var d := RngStreams.new(12345)
	var only_prophecy := d.stream(&"prophecy").randi()
	var e := RngStreams.new(12345)
	e.stream(&"events").randi()
	e.stream(&"events").randi()
	var prophecy_after_events := e.stream(&"prophecy").randi()
	_check(only_prophecy == prophecy_after_events, "using one stream perturbed another")

func _rng_snapshot_restore() -> void:
	var a := RngStreams.new(7)
	for i in 5:
		a.stream(&"prophecy").randi()
	var snap := a.snapshot()

	var expected: Array = []
	for i in 5:
		expected.append(a.stream(&"prophecy").randi())

	var b := RngStreams.new(0)
	b.restore(snap)
	var got: Array = []
	for i in 5:
		got.append(b.stream(&"prophecy").randi())
	_check(expected == got, "restore() did not resume the identical sequence")

func _rng_json_roundtrip() -> void:
	var a := RngStreams.new(4242)
	for i in 9:
		a.stream(&"resolution").randf()
	var snap := a.snapshot()
	var reparsed: Variant = JSON.parse_string(JSON.stringify(snap))

	var b := RngStreams.new(0)
	b.restore(reparsed)

	var ea: Array = []
	var eb: Array = []
	for i in 6:
		ea.append(a.stream(&"resolution").randi())
		eb.append(b.stream(&"resolution").randi())
	_check(ea == eb, "RNG state did not survive a JSON string round-trip")

# --- Serializer -----------------------------------------------------------

func _serializer() -> void:
	var src := {
		"id": &"lantern_market",
		"nested": {"pos": Vector2(3, 4), "tags": [&"a", &"b"]},
		"n": 5,
	}
	var text := JSON.stringify(Serializer.to_primitive(src))
	var back: Variant = Serializer.from_primitive(JSON.parse_string(text))
	_check(back["id"] == "lantern_market", "StringName did not flatten to String")
	_check(back["nested"]["pos"] == Vector2(3, 4), "Vector2 did not survive round-trip")
	_check(int(back["n"]) == 5, "number did not survive round-trip")

# --- GameState ---------------------------------------------------------

func _game_state_roundtrip() -> void:
	GameState.new_game(555)
	GameState.company = {"coin": 30}
	GameState.world = {"week": 1}
	var d := GameState.to_dict()

	GameState.reset()
	GameState.from_dict(d)
	_check(GameState.seed_value == 555, "seed lost across GameState round-trip")
	_check(int(GameState.company.get("coin", -1)) == 30, "company dict lost across round-trip")
	_check(int(d.get("schema_version", -1)) == GameState.SCHEMA_VERSION, "schema_version missing from to_dict()")
	GameState.reset()

# --- SaveManager -----------------------------------------------------------

func _save_manager_roundtrip() -> void:
	GameState.new_game(2024)
	GameState.company = {"coin": 77, "suspicion": 4}
	var slot := &"__test_slot"

	var ok := SaveManager.write(slot, GameState.to_dict())
	_check(ok, "SaveManager.write returned false")

	var loaded := SaveManager.read(slot)
	_check(not loaded.is_empty(), "SaveManager.read returned empty")
	_check(int(loaded.get("seed", -1)) == 2024, "seed not preserved through save file")
	_check(int((loaded.get("company", {}) as Dictionary).get("coin", -1)) == 77, "company not preserved through save file")

	DirAccess.remove_absolute("user://saves/__test_slot.json")
	GameState.reset()

func _save_manager_missing() -> void:
	var loaded := SaveManager.read(&"__does_not_exist__")
	_check(loaded.is_empty(), "reading a missing slot should return an empty dictionary")
