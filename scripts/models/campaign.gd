class_name Campaign
extends RefCounted
## The whole mutable state of one playthrough. This is what the save file is.
## Systems operate on a Campaign passed in; GameState holds the live one.

var scenario_id: StringName = &""
var week: int = 1
var phase: int = 0            ## 0..5, see TimeSystem.Phase
var total_weeks: int = 7
var ended: bool = false
var ending_id: StringName = &""

var company: CompanyState
var office_tier: StringName = &"market_stall"
var prophecies: Array[ProphecyInstance] = []
var appointments: Array[Appointment] = []
var operations: Array[OperationInstance] = []
var evidence: Array[EvidenceThread] = []
var staff: Array[StaffMember] = []
var outcome_bias: Dictionary = {}   ## StringName -> float, standing world nudges
var flags: Dictionary = {}          ## misc bookkeeping (event cooldowns etc., later)

var rng: RngStreams

func _init() -> void:
	company = CompanyState.new()
	rng = RngStreams.new(0)

static func new_from_scenario(s: ScenarioDef, master_seed: int) -> Campaign:
	var c := Campaign.new()
	c.scenario_id = s.id
	c.total_weeks = s.weeks
	c.week = 1
	c.phase = 0
	c.company.coin = s.start_coin
	c.company.insight = s.start_insight
	c.company.action_points = s.start_action_points
	c.company.credibility = s.start_credibility
	c.company.suspicion = s.start_suspicion
	c.rng = RngStreams.new(master_seed)
	return c

## A transient view for scoring/resolution — WorldState is not stored, it is
## assembled from current company stats + standing biases each time it is needed.
func world_view() -> WorldState:
	var w := WorldState.new()
	w.week = week
	w.credibility = company.credibility
	w.suspicion = company.suspicion
	for k in outcome_bias:
		w.outcome_bias[StringName(k)] = float(outcome_bias[k])
	return w

## Spend through here so resources_changed fires on success.
func spend(coin_cost: int, ap_cost: int) -> bool:
	if not company.spend(coin_cost, ap_cost):
		return false
	EventBus.resources_changed.emit(company.snapshot())
	return true

func grant(deltas: Dictionary) -> void:
	company.apply_deltas(deltas)
	EventBus.resources_changed.emit(company.snapshot())

func to_dict() -> Dictionary:
	return {
		"scenario_id": String(scenario_id),
		"week": week,
		"phase": phase,
		"total_weeks": total_weeks,
		"ended": ended,
		"ending_id": String(ending_id),
		"office_tier": String(office_tier),
		"company": company.to_dict(),
		"prophecies": prophecies.map(func(p: ProphecyInstance) -> Dictionary: return p.to_dict()),
		"appointments": appointments.map(func(a: Appointment) -> Dictionary: return a.to_dict()),
		"operations": operations.map(func(o: OperationInstance) -> Dictionary: return o.to_dict()),
		"evidence": evidence.map(func(e: EvidenceThread) -> Dictionary: return e.to_dict()),
		"staff": staff.map(func(s: StaffMember) -> Dictionary: return s.to_dict()),
		"outcome_bias": _bias_strings(),
		"flags": flags.duplicate(true),
		"rng": rng.snapshot(),
	}

static func from_dict(d: Dictionary) -> Campaign:
	var c := Campaign.new()
	c.scenario_id = StringName(d.get("scenario_id", ""))
	c.week = int(d.get("week", 1))
	c.phase = int(d.get("phase", 0))
	c.total_weeks = int(d.get("total_weeks", 7))
	c.ended = bool(d.get("ended", false))
	c.ending_id = StringName(d.get("ending_id", ""))
	c.office_tier = StringName(d.get("office_tier", "market_stall"))
	c.company = CompanyState.from_dict(d.get("company", {}))
	c.prophecies.assign((d.get("prophecies", []) as Array).map(
		func(pd: Dictionary) -> ProphecyInstance: return ProphecyInstance.from_dict(pd)))
	c.appointments.assign((d.get("appointments", []) as Array).map(
		func(ad: Dictionary) -> Appointment: return Appointment.from_dict(ad)))
	c.operations.assign((d.get("operations", []) as Array).map(
		func(od: Dictionary) -> OperationInstance: return OperationInstance.from_dict(od)))
	c.evidence.assign((d.get("evidence", []) as Array).map(
		func(ed: Dictionary) -> EvidenceThread: return EvidenceThread.from_dict(ed)))
	c.staff.assign((d.get("staff", []) as Array).map(
		func(sd: Dictionary) -> StaffMember: return StaffMember.from_dict(sd)))
	for k in (d.get("outcome_bias", {}) as Dictionary):
		c.outcome_bias[StringName(k)] = float(d["outcome_bias"][k])
	c.flags = (d.get("flags", {}) as Dictionary).duplicate(true)
	c.rng = RngStreams.new(0)
	c.rng.restore(d.get("rng", {}))
	return c

func _bias_strings() -> Dictionary:
	var out: Dictionary = {}
	for k in outcome_bias:
		out[String(k)] = outcome_bias[k]
	return out
