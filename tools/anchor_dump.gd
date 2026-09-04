extends Node
## Dumps a location's gameplay anchors to JSON, so an art pass can be planned
## against what the room actually contains rather than against what someone
## remembers it containing.
##
##   godot --headless res://tools/anchor_dump.tscn -- --location lantern_market
##   godot --headless res://tools/anchor_dump.tscn -- --location lantern_market --out res://art/source/street/anchors.json
##
## This is the "record every doorway, interaction, NPC route and solid boundary
## before art is replaced" step. Re-run it after any map change and diff the
## result: if an anchor moved, the art built around it needs revisiting.

const LOCATIONS := {
	&"oracle_shop": "res://scenes/locations/oracle_shop.tscn",
	&"back_room": "res://scenes/locations/back_room.tscn",
	&"lantern_market": "res://scenes/locations/lantern_market.tscn",
	&"central_square": "res://scenes/locations/central_square.tscn",
	&"civic_temple_quarter": "res://scenes/locations/civic_temple_quarter.tscn",
}
const TILE := 16

func _ready() -> void:
	ContentDB.ensure_loaded()
	var location := _arg("--location", "lantern_market")
	var out_path := _arg("--out", "")
	if not LOCATIONS.has(StringName(location)):
		push_error("anchor_dump: unknown location '%s'" % location)
		get_tree().quit(1)
		return

	var room := load(LOCATIONS[StringName(location)]).instantiate() as Room
	add_child(room)
	await get_tree().process_frame

	var data := _describe(location, room)
	var text := JSON.stringify(data, "  ")
	if out_path.is_empty():
		print(text)
	else:
		var f := FileAccess.open(out_path, FileAccess.WRITE)
		if f == null:
			push_error("anchor_dump: cannot write %s" % out_path)
			get_tree().quit(1)
			return
		f.store_string(text + "\n")
		f.close()
		print("anchor_dump: wrote %s (%d anchors)" % [out_path, _anchor_count(data)])
	room.queue_free()
	get_tree().quit(0)

func _arg(flag: String, fallback: String) -> String:
	var args := OS.get_cmdline_user_args()
	var i := args.find(flag)
	if i >= 0 and i + 1 < args.size():
		return args[i + 1]
	return fallback

func _anchor_count(d: Dictionary) -> int:
	var n := 0
	for key in ["doors", "spawns", "examinables", "field_sites", "town_rites", "npcs", "ambient_homes"]:
		n += (d.get(key, []) as Array).size()
	return n

func _describe(location: String, room: Room) -> Dictionary:
	var doors: Array = []
	var examinables: Array = []
	var field_sites: Array = []
	var rites: Array = []
	var npcs: Array = []

	for child in room.get_children():
		if child is Door:
			doors.append(_at(room, child.position, {
				"target": String(child.target_location),
				"target_spawn": String(child.target_spawn),
				"enter_facing": String(child.enter_facing),
			}))
		elif child is FieldSite:
			field_sites.append(_at(room, child.position, {
				"site_id": String(child.site_id),
				"operation": String(FieldSiteSystem.operation_for(child.site_id)),
				"open_phases": FieldSiteSystem.site(child.site_id).get("open_phases", []),
				"prompt": str(FieldSiteSystem.site(child.site_id).get("prompt", "")),
			}))
		elif child is TownRite:
			rites.append(_at(room, child.position, {
				"rite_id": String(child.rite_id),
				"prompt": str(TownRiteSystem.rite(child.rite_id).get("prompt", "")),
			}))
		elif child is Informant:
			npcs.append(_at(room, child.position, {"kind": "informant", "prompt": child.get_prompt()}))
		elif child is Interactable:
			examinables.append(_at(room, child.position, {"prompt": child.prompt}))

	var spawns: Array = []
	var spawn_root := room.get_node_or_null("Spawns")
	if spawn_root != null:
		for m in spawn_root.get_children():
			spawns.append(_at(room, m.position, {
				"id": m.name, "facing": str(m.get("facing")),
			}))

	var ambient: Array = []
	var ambient_root := room.get_node_or_null("AmbientSpawns")
	if ambient_root != null:
		for m in ambient_root.get_children():
			ambient.append(_at(room, m.position, {"id": m.name}))

	var bounds: Rect2 = room.bounds
	var cols := int(bounds.size.x / TILE)
	var rows := int(bounds.size.y / TILE)
	return {
		"location": location,
		"generated_by": "tools/anchor_dump.tscn",
		"tile": TILE,
		"grid": {"cols": cols, "rows": rows},
		"bounds_px": {"x": bounds.position.x, "y": bounds.position.y,
			"w": bounds.size.x, "h": bounds.size.y},
		"doors": doors,
		"spawns": spawns,
		"examinables": examinables,
		"field_sites": field_sites,
		"town_rites": rites,
		"npcs": npcs,
		"ambient_homes": ambient,
		"solid_runs": _solid_runs(room, cols, rows),
		"walkable_cells": _walkable_count(room, cols, rows),
	}

func _at(room: Room, pos: Vector2, extra: Dictionary) -> Dictionary:
	var cell := room.cell_of(pos)
	var d := {"cell": [cell.x, cell.y], "world": [pos.x, pos.y]}
	d.merge(extra)
	return d

## Solid cells collapsed into horizontal runs per row. Far more readable than a
## few hundred cell pairs, and it is the form an artist actually needs: "row 12
## is solid from x=1 to x=8" is a wall to paint.
func _solid_runs(room: Room, cols: int, rows: int) -> Array:
	var runs: Array = []
	for y in rows:
		var start := -1
		for x in range(cols + 1):
			var solid := x < cols and not room.is_walkable(Vector2i(x, y))
			if solid and start < 0:
				start = x
			elif not solid and start >= 0:
				runs.append({"row": y, "from_x": start, "to_x": x - 1})
				start = -1
	return runs

func _walkable_count(room: Room, cols: int, rows: int) -> int:
	var n := 0
	for y in rows:
		for x in cols:
			if room.is_walkable(Vector2i(x, y)):
				n += 1
	return n
