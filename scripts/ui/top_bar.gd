extends PanelContainer
## Persistent office header: date/phase left, resources centre, company stats
## right (design doc §14 "Screen layout"). Reads GameState.campaign, listens to
## EventBus for changes.

func _ready() -> void:
	EventBus.phase_advanced.connect(func(_w: int, _p: int) -> void: _refresh())
	EventBus.week_advanced.connect(func(_w: int) -> void: _refresh())
	EventBus.resources_changed.connect(func(_s: Dictionary) -> void: _refresh())
	EventBus.scenario_ended.connect(func(_id: StringName) -> void: _refresh())
	_refresh()

func _refresh() -> void:
	var c := GameState.campaign
	if c == null:
		return
	%Date.text = "Week %d / %d      %s" % [c.week, c.total_weeks, TimeSystem.phase_name(c.phase)]
	var co := c.company
	%Resources.text = "Coin %d       Insight %d       Actions %d" % [co.coin, co.insight, co.action_points]
	%Stats.text = "Credibility %d       Suspicion %d" % [co.credibility, co.suspicion]
