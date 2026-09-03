extends RefCounted
## M8: save hardening (.bak recovery, corrupt-file tolerance), settings
## persistence, and the slot listing.

var failures: Array[String] = []

func run() -> Array[String]:
	failures.clear()
	ContentDB.ensure_loaded()
	_clear()
	_write_read_roundtrip()
	_bak_recovers_a_corrupt_primary()
	_corrupt_with_no_bak_returns_empty()
	_settings_persist_across_reload()
	_list_detailed_shape()
	_clear()
	GameState.reset()
	return failures

func _check(cond: bool, msg: String) -> void:
	if not cond:
		failures.append(msg)

func _clear() -> void:
	var d := DirAccess.open("user://saves")
	if d != null:
		for f in d.get_files():
			d.remove(f)

func _coin_of(loaded: Dictionary) -> int:
	return int((loaded.get("campaign", {}) as Dictionary).get("company", {}).get("coin", -999))

func _write_read_roundtrip() -> void:
	GameState.new_game(4242)
	GameState.campaign.company.coin = 91
	_check(SaveManager.write(&"slot_a", GameState.to_dict()), "write returned false")
	_check(_coin_of(SaveManager.read(&"slot_a")) == 91, "coin not preserved through a plain save")
	GameState.reset()

func _bak_recovers_a_corrupt_primary() -> void:
	GameState.new_game(7)
	GameState.campaign.company.credibility = 33
	SaveManager.write(&"slot_b", GameState.to_dict())

	var good := FileAccess.get_file_as_string("user://saves/slot_b.json")
	var bak := FileAccess.open("user://saves/slot_b.json.bak", FileAccess.WRITE)
	bak.store_string(good)
	bak.close()
	var corrupt := FileAccess.open("user://saves/slot_b.json", FileAccess.WRITE)
	corrupt.store_string("{ this is not valid json ")
	corrupt.close()

	var loaded := SaveManager.read(&"slot_b")
	_check(not loaded.is_empty(), "read did not fall back to the .bak on a corrupt primary")
	_check(int((loaded.get("campaign", {}) as Dictionary).get("company", {}).get("credibility", 0)) == 33,
		"recovered .bak content was wrong")
	GameState.reset()

func _corrupt_with_no_bak_returns_empty() -> void:
	var f := FileAccess.open("user://saves/slot_c.json", FileAccess.WRITE)
	f.store_string("not json at all")
	f.close()
	_check(SaveManager.read(&"slot_c").is_empty(), "a corrupt file with no .bak should read as empty, not crash")

func _settings_persist_across_reload() -> void:
	var rm0 := Settings.reduced_motion
	var sc0 := Settings.interface_scale

	var key0 := Settings.key_for(&"pause_menu")
	Settings.set_reduced_motion(true)
	Settings.set_interface_scale(1.25)
	Settings.rebind(&"pause_menu", KEY_BACKSPACE)

	Settings.load_from_disk()
	_check(Settings.reduced_motion == true, "reduced_motion did not persist")
	_check(absf(Settings.interface_scale - 1.25) < 0.001, "interface_scale did not persist")
	_check(Settings.key_for(&"pause_menu") == KEY_BACKSPACE, "key rebind did not persist")

	Settings.set_reduced_motion(rm0)
	Settings.set_interface_scale(sc0)
	Settings.rebind(&"pause_menu", key0)

func _list_detailed_shape() -> void:
	_clear()
	GameState.new_game(1)
	SaveManager.write(&"row_one", GameState.to_dict())
	SaveManager.write(&"row_two", GameState.to_dict())
	var rows := SaveManager.list_detailed()
	_check(rows.size() == 2, "list_detailed returned %d rows, expected 2" % rows.size())
	for r in rows:
		_check(r.has("slot") and r.has("modified") and r.has("week"), "list_detailed row missing keys: %s" % r)
		_check(not r["empty"], "a freshly written save reported as empty")
	GameState.reset()
