extends Node
## SaveManager — versioned, near-atomic JSON saves.
##
## Knows nothing about game rules. It serialises whatever GameState.to_dict()
## returns, wraps it with metadata, writes it through a temp file, and runs the
## migration hook on load.
##
## Atomicity: we write <slot>.json.tmp fully, then replace <slot>.json. On
## Windows a rename onto an existing file fails, so the existing file is removed
## first — a tiny window where a crash loses only the newest write while older
## autosaves remain intact. M8 hardens this with a .bak generation.

const SAVE_DIR := "user://saves"
const SAVE_EXT := ".json"
const MANUAL_SLOT := &"manual"
const AUTOSAVE_PREFIX := "autosave_"
const AUTOSAVE_COUNT := 3

signal save_written(slot: StringName)
signal save_failed(slot: StringName, reason: String)

func _ready() -> void:
	DirAccess.make_dir_recursive_absolute(SAVE_DIR)
	EventBus.phase_advanced.connect(_on_phase_advanced)

## Autosave at every phase boundary for a running campaign (design doc §15).
func _on_phase_advanced(_week: int, _phase: int) -> void:
	if GameState.active and GameState.campaign != null and not GameState.campaign.ended:
		autosave(GameState.to_dict())

# --- Queries -------------------------------------------------------------

func has_any_save() -> bool:
	return not _slot_files().is_empty()

func newest_slot() -> StringName:
	var best := ""
	var best_time := -1
	for slot in _slot_files():
		var t := FileAccess.get_modified_time(_path(slot))
		if t > best_time:
			best_time = t
			best = slot
	return StringName(best)

# --- Write -------------------------------------------------------------

func write(slot: StringName, payload: Dictionary) -> bool:
	var wrapped := {
		"schema_version": int(payload.get("schema_version", GameState.SCHEMA_VERSION)),
		"game_version": str(payload.get("game_version", GameState.project_version())),
		"seed": int(payload.get("seed", 0)),
		"saved_at": Time.get_datetime_string_from_system(true),
		"data": payload,
	}
	var text := JSON.stringify(Serializer.to_primitive(wrapped), "\t")

	var final_path := _path(str(slot))
	var tmp_path := final_path + ".tmp"

	var f := FileAccess.open(tmp_path, FileAccess.WRITE)
	if f == null:
		save_failed.emit(slot, "cannot open %s (err %d)" % [tmp_path, FileAccess.get_open_error()])
		return false
	f.store_string(text)
	f.close()

	# temp -> (keep previous as .bak) -> final. If a crash lands between the two
	# renames, read() falls back to the .bak.
	var bak_path := final_path + ".bak"
	if FileAccess.file_exists(final_path):
		if FileAccess.file_exists(bak_path):
			DirAccess.remove_absolute(bak_path)
		DirAccess.rename_absolute(final_path, bak_path)
	var err := DirAccess.rename_absolute(tmp_path, final_path)
	if err != OK:
		# put the previous file back
		if FileAccess.file_exists(bak_path):
			DirAccess.rename_absolute(bak_path, final_path)
		save_failed.emit(slot, "rename failed (err %d)" % err)
		return false
	if FileAccess.file_exists(bak_path):
		DirAccess.remove_absolute(bak_path)

	save_written.emit(slot)
	return true

## Rotate autosave_1..N-1 down a slot, then write the freshest to autosave_1.
func autosave(payload: Dictionary) -> void:
	for i in range(AUTOSAVE_COUNT, 1, -1):
		var newer := _path(AUTOSAVE_PREFIX + str(i - 1))
		var older := _path(AUTOSAVE_PREFIX + str(i))
		if FileAccess.file_exists(newer):
			if FileAccess.file_exists(older):
				DirAccess.remove_absolute(older)
			DirAccess.rename_absolute(newer, older)
	write(StringName(AUTOSAVE_PREFIX + "1"), payload)

# --- Read -------------------------------------------------------------

## Returns the migrated campaign dictionary, or {} if missing/unreadable.
## Falls back to the .bak if the primary file is corrupt.
func read(slot: StringName) -> Dictionary:
	var primary := _path(str(slot))
	var d := _read_file(primary)
	if not d.is_empty():
		return d
	var bak := primary + ".bak"
	if FileAccess.file_exists(bak):
		push_warning("SaveManager: %s unreadable; recovering from .bak" % primary)
		return _read_file(bak)
	return {}

func _read_file(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		return {}
	var text := FileAccess.get_file_as_string(path)
	var parsed: Variant = JSON.parse_string(text)
	if typeof(parsed) != TYPE_DICTIONARY:
		push_warning("SaveManager: %s is not valid JSON" % path)
		return {}
	var wrapped: Dictionary = Serializer.from_primitive(parsed)
	if not (wrapped.get("data") is Dictionary):
		return {}
	return migrate(wrapped["data"], int(wrapped.get("schema_version", 1)))

## Slot summaries for a save/load UI, newest first.
func list_detailed() -> Array:
	var rows: Array = []
	for slot in _slot_files():
		var raw := _read_file(_path(slot))
		var camp: Dictionary = raw
		rows.append({
			"slot": slot,
			"modified": FileAccess.get_modified_time(_path(slot)),
			"week": int(camp.get("week", (camp.get("campaign", {}) as Dictionary).get("week", 0))),
			"empty": raw.is_empty(),
		})
	rows.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a["modified"] > b["modified"])
	return rows

func delete(slot: StringName) -> void:
	for suffix: String in ["", ".bak", ".tmp"]:
		var p: String = _path(str(slot)) + suffix
		if FileAccess.file_exists(p):
			DirAccess.remove_absolute(p)

## Entry point for save migrations. Steps a save's `data` payload up one schema
## version at a time until it matches the current one.
func migrate(data: Dictionary, from_version: int) -> Dictionary:
	var v := from_version
	var out := data
	while v < GameState.SCHEMA_VERSION:
		match v:
			1:
				out = _migrate_1_to_2(out)
				v = 2
			_:
				push_warning("SaveManager: no migration path from schema v%d; loaded as-is." % v)
				return out
	if v > GameState.SCHEMA_VERSION:
		push_warning("SaveManager: save schema v%d is newer than v%d; loaded as-is." % [v, GameState.SCHEMA_VERSION])
	return out

## v1 (M0/M1) stored flat company/world dicts and had no Campaign. Wrap what
## carries over into a v2 Campaign shell using scenario defaults for the rest.
func _migrate_1_to_2(d: Dictionary) -> Dictionary:
	var old_company: Dictionary = d.get("company", {})
	return {
		"schema_version": 2,
		"game_version": d.get("game_version", ""),
		"seed": d.get("seed", 0),
		"active": d.get("active", false),
		"campaign": {
			"scenario_id": "lantern_market",
			"week": 1, "phase": 0, "total_weeks": 7,
			"ended": false, "ending_id": "",
			"company": {
				"coin": int(old_company.get("coin", 40)),
				"insight": int(old_company.get("insight", 0)),
				"action_points": int(old_company.get("action_points", 3)),
				"credibility": int(old_company.get("credibility", 20)),
				"suspicion": int(old_company.get("suspicion", 0)),
			},
			"prophecies": [],
			"outcome_bias": {},
			"flags": {},
			"rng": {"master_seed": str(d.get("seed", 0)), "streams": {}},
		},
	}

# --- Internals -------------------------------------------------------------

func _slot_files() -> PackedStringArray:
	var out := PackedStringArray()
	var d := DirAccess.open(SAVE_DIR)
	if d == null:
		return out
	for file_name in d.get_files():
		if file_name.ends_with(SAVE_EXT):
			out.append(file_name.get_basename())
	return out

func _path(slot: String) -> String:
	return "%s/%s%s" % [SAVE_DIR, slot, SAVE_EXT]
