class_name CompanyState
extends RefCounted
## The company's resource ledger (design doc §6). Pure data. A system that
## mutates it is responsible for emitting EventBus.resources_changed — go
## through Campaign.spend() / Campaign.grant() so that happens automatically.
##
## Coin may go negative (debt is allowed briefly, §6). The others floor at 0.

var coin: int = 0
var insight: int = 0
var action_points: int = 0
var credibility: int = 0
var suspicion: int = 0

func snapshot() -> Dictionary:
	return {
		"coin": coin,
		"insight": insight,
		"action_points": action_points,
		"credibility": credibility,
		"suspicion": suspicion,
	}

func can_afford(coin_cost: int, ap_cost: int) -> bool:
	return coin >= coin_cost and action_points >= ap_cost

## Atomic: debits both coin and action points, or neither. Returns false and
## changes nothing when the cost cannot be met.
func spend(coin_cost: int, ap_cost: int) -> bool:
	if not can_afford(coin_cost, ap_cost):
		return false
	coin -= coin_cost
	action_points -= ap_cost
	return true

func apply_deltas(d: Dictionary) -> void:
	coin += int(d.get("coin", 0))
	insight += int(d.get("insight", 0))
	action_points += int(d.get("action_points", 0))
	credibility += int(d.get("credibility", 0))
	suspicion += int(d.get("suspicion", 0))
	insight = maxi(0, insight)
	action_points = maxi(0, action_points)
	credibility = maxi(0, credibility)
	suspicion = maxi(0, suspicion)

func to_dict() -> Dictionary:
	return snapshot()

static func from_dict(d: Dictionary) -> CompanyState:
	var c := CompanyState.new()
	c.coin = int(d.get("coin", 0))
	c.insight = int(d.get("insight", 0))
	c.action_points = int(d.get("action_points", 0))
	c.credibility = int(d.get("credibility", 0))
	c.suspicion = int(d.get("suspicion", 0))
	return c
