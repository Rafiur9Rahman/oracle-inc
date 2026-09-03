extends Node
## Mutable run state. Autoload singleton named "GameState".
## Screens read these values and listen to `stats_changed`.

signal stats_changed

var reputation: int
var suspicion: int
var wealth: int
var round_number: int
var last_won: bool = false

func _ready() -> void:
	reset()

func reset() -> void:
	reputation = Balance.START_REPUTATION
	suspicion = Balance.START_SUSPICION
	wealth = Balance.START_WEALTH
	round_number = 1
	last_won = false
	stats_changed.emit()

func can_afford(action: String) -> bool:
	return wealth >= int(Balance.ACTION[action]["cost"])

## Apply a result dictionary from Resolve.run(). Does not advance the round.
func apply_result(result: Dictionary) -> void:
	reputation = maxi(0, reputation + int(result["rep_delta"]))
	wealth = maxi(0, wealth + int(result["gold_delta"]))
	suspicion = maxi(0, suspicion + int(result["suspicion_delta"]))
	stats_changed.emit()

func is_exposed() -> bool:
	return suspicion >= Balance.SUSPICION_LOSS

func is_final_round() -> bool:
	return round_number >= Balance.TOTAL_ROUNDS

func next_round() -> void:
	round_number += 1
	stats_changed.emit()

func ending_title() -> String:
	for tier in Balance.ENDINGS:
		if reputation >= int(tier[0]):
			return String(tier[1])
	return "Forgotten street teller"
