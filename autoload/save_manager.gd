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

func write(slot: StringName, campaign: Dictionary) -> bool:
	var wrapped := {
		"schema_version": int(campaign.get("schema_version", GameState.SCHEMA_VERSION)),
		"game_version": str(campaign.get("game_version", GameState.project_version())),
		"seed": int(campaign.get("seed", 0)),
		"saved_at": Time.get_datetime_string_from_system(true),
		"data": campaign,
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

	if FileAccess.file_exists(final_path):
		DirAccess.remove_absolute(final_path)
	var err := DirAccess.rename_absolute(tmp_path, final_path)
	if err != OK:
		save_failed.emit(slot, "rename failed (err %d)" % err)
		return false

	save_written.emit(slot)
	return true

## Rotate autosave_1..N-1 down a slot, then write the freshest to autosave_1.
func autosave(campaign: Dictionary) -> void:
	for i in range(AUTOSAVE_COUNT, 1, -1):
		var newer := _path(AUTOSAVE_PREFIX + str(i - 1))
		var older := _path(AUTOSAVE_PREFIX + str(i))
		if FileAccess.file_exists(newer):
			if FileAccess.file_exists(older):
				DirAccess.remove_absolute(older)
			DirAccess.rename_absolute(newer, older)
	write(StringName(AUTOSAVE_PREFIX + "1"), campaign)

# --- Read -------------------------------------------------------------

## Returns the migrated campaign dictionary, or {} if missing/unreadable.
func read(slot: StringName) -> Dictionary:
	var path := _path(str(slot))
	if not FileAccess.file_exists(path):
		return {}
	var text := FileAccess.get_file_as_string(path)
	var parsed: Variant = JSON.parse_string(text)
	if typeof(parsed) != TYPE_DICTIONARY:
		push_warning("SaveManager: %s is not valid JSON; ignoring." % path)
		return {}
	var wrapped: Dictionary = Serializer.from_primitive(parsed)
	var campaign: Dictionary = wrapped.get("data", {})
	var from_version := int(wrapped.get("schema_version", 1))
	return migrate(campaign, from_version)

## Entry point for save migrations. No-op today; the seam exists from M0 so
## every future schema bump has a home.
func migrate(campaign: Dictionary, from_version: int) -> Dictionary:
	var v := from_version
	# while v < GameState.SCHEMA_VERSION:
	#     match v: 1: campaign = _v1_to_v2(campaign); v = 2
	if v != GameState.SCHEMA_VERSION:
		push_warning("SaveManager: schema v%d != current v%d; loaded without migration." % [v, GameState.SCHEMA_VERSION])
	return campaign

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
