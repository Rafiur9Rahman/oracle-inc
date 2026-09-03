class_name RngStreams
extends RefCounted
## Deterministic named RNG sub-streams derived from one master seed.
##
## WHY: adding a new stream never perturbs the sequences of existing streams, so
## a save created before a system existed still resolves identically once that
## system is added. Each system draws from its own named stream, in a fixed
## order within a resolution step.
##
## Save format note: RandomNumberGenerator.state is a uint64. JSON numbers are
## float64 and cannot hold it losslessly, so seed and state are stored as
## decimal strings in snapshot() / restore().

var _master_seed: int
var _streams: Dictionary = {}  # StringName -> RandomNumberGenerator

func _init(master_seed: int = 0) -> void:
	_master_seed = master_seed

func master_seed() -> int:
	return _master_seed

## Get (creating on first use) the named stream.
func stream(name: StringName) -> RandomNumberGenerator:
	if not _streams.has(name):
		var rng := RandomNumberGenerator.new()
		rng.seed = _derive(name)
		_streams[name] = rng
	return _streams[name]

func _derive(name: StringName) -> int:
	# Stable mix of master seed + stream name into a 64-bit seed.
	return hash("%d::%s" % [_master_seed, name])

## Serialisable capture of every stream's current position.
func snapshot() -> Dictionary:
	var streams: Dictionary = {}
	for name in _streams:
		var rng: RandomNumberGenerator = _streams[name]
		streams[String(name)] = {"seed": str(rng.seed), "state": str(rng.state)}
	return {"master_seed": str(_master_seed), "streams": streams}

## Rebuild streams from a snapshot(). Streams not present in data are recreated
## lazily from the master seed on next stream() call.
func restore(data: Dictionary) -> void:
	_master_seed = int(str(data.get("master_seed", "0")))
	_streams.clear()
	var streams: Dictionary = data.get("streams", {})
	for key in streams:
		var s: Dictionary = streams[key]
		var rng := RandomNumberGenerator.new()
		rng.seed = int(str(s.get("seed", "0")))
		rng.state = int(str(s.get("state", "0")))
		_streams[StringName(key)] = rng
