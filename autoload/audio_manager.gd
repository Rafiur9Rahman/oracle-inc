extends Node
## Audio hooks. No audio ships with the slice — every cue points at a file that
## does not exist yet, so play() is silent until the .ogg is dropped in.
## The point of this milestone is that the wiring is done.

const SFX := {
	&"wax_seal": "res://audio/sfx/wax_seal.ogg",
	&"quill": "res://audio/sfx/quill.ogg",
	&"coin": "res://audio/sfx/coin.ogg",
	&"paper": "res://audio/sfx/paper.ogg",
	&"drawer": "res://audio/sfx/drawer.ogg",
	&"doorbell": "res://audio/sfx/doorbell.ogg",  # a client enters the shop
	&"prophecy_motif": "res://audio/sfx/prophecy_motif.ogg",  # the distinct three-note fulfilment cue (§14)
}

var _players: Array[AudioStreamPlayer] = []
var _cache: Dictionary = {}
var _last_coin: int = -999999

func _ready() -> void:
	for i in 6:
		var p := AudioStreamPlayer.new()
		p.bus = "SFX" if AudioServer.get_bus_index("SFX") >= 0 else "Master"
		add_child(p)
		_players.append(p)

	EventBus.prophecy_sealed.connect(func(_id: StringName) -> void: play(&"wax_seal"))
	EventBus.operation_scheduled.connect(func(_id: StringName) -> void: play(&"quill"))
	EventBus.office_upgraded.connect(func(_t: StringName) -> void: play(&"drawer"))
	EventBus.prophecy_resolved.connect(_on_resolved)
	EventBus.resources_changed.connect(_on_resources)

func play(cue: StringName, volume_db: float = 0.0) -> void:
	var stream := _load(cue)
	if stream == null:
		return
	for p in _players:
		if not p.playing:
			p.stream = stream
			p.volume_db = volume_db
			p.play()
			return

func _load(cue: StringName) -> AudioStream:
	if _cache.has(cue):
		return _cache[cue]
	var path: String = SFX.get(cue, "")
	var s: AudioStream = null
	if not path.is_empty() and ResourceLoader.exists(path):
		s = load(path)
	_cache[cue] = s
	return s

func _on_resolved(_id: StringName, report: Dictionary) -> void:
	if String(report.get("verdict", "")) in ["exact", "interpretive"]:
		play(&"prophecy_motif")

func _on_resources(snapshot: Dictionary) -> void:
	var coin := int(snapshot.get("coin", _last_coin))
	if _last_coin != -999999 and coin > _last_coin:
		play(&"coin")
	_last_coin = coin
