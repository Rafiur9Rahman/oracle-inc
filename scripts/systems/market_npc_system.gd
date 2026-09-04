class_name MarketNpcSystem
extends RefCounted
## Spawns ambient town life from a room's AmbientSpawns markers — the exterior
## parallel to NPCScheduleSystem (which only populates the oracle shop). Pure
## logic apart from instancing the ambient NPC scene into the room.
##
## Ambient NPCs carry NO save state: they are decorative and always spawn as the
## full roster from the room's AmbientSpawns markers, so a save/load simply
## rebuilds them. If per-NPC position continuity is ever wanted, persist it under
## flags["market_npcs"] here rather than in the actor.

const AMBIENT := preload("res://scenes/npcs/ambient_npc.tscn")

## Called whenever a walkable location loads. Interior rooms omit the marker
## container, so they no-op without a hard-coded location allow-list.
static func populate(campaign: Campaign, room: Room) -> void:
	if room == null:
		return
	var markers := room.get_node_or_null(^"AmbientSpawns")
	if markers == null:
		return
	for existing in room.get_children():
		if existing is AmbientNpc:
			return  # already populated this room instance
	for m: Node2D in markers.get_children():
		var npc := AMBIENT.instantiate()
		room.add_child(npc)
		npc.setup(room, room.cell_of(m.position), _seed_for(campaign, room.location_id, m.name))

## Deterministic per-marker seed so a given campaign's crowd behaves the same way
## on every visit, without drawing from the campaign RNG streams.
static func _seed_for(campaign: Campaign, location_id: StringName, marker_name: StringName) -> int:
	return hash("%s/%s/%s" % [campaign.scenario_id, location_id, marker_name])
