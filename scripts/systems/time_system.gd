class_name TimeSystem
extends RefCounted
## Drives the calendar: six phases per week (design doc §4), seven weeks, then
## the scenario ends. Pure logic on a Campaign; emits facts through EventBus.
## Does not persist anything — SaveManager autosaves on phase_advanced.

enum Phase {
	MORNING_INTELLIGENCE,
	APPOINTMENTS,
	READING,
	OPERATIONS,
	RESOLUTION,
	EVENING,
}
const PHASE_COUNT := 6
const PHASE_NAMES := [
	"Morning intelligence",
	"Client appointments",
	"Reading & prophecy",
	"Operations",
	"Resolution",
	"Evening management",
]

static func phase_name(phase: int) -> String:
	return PHASE_NAMES[clampi(phase, 0, PHASE_COUNT - 1)]

## Advance exactly one phase. Mutates `campaign`, emits EventBus signals.
## Returns true if the campaign is still running afterwards.
static func advance_phase(campaign: Campaign) -> bool:
	if campaign.ended:
		return false

	# Activity during the phase just finished (resolutions, events) may have
	# pushed suspicion past the point of no return.
	if _hard_fail(campaign):
		_end(campaign, &"exposed_fraud")
		return false

	campaign.phase += 1
	if campaign.phase >= PHASE_COUNT:
		campaign.phase = 0
		campaign.week += 1
		_begin_week(campaign)
		EventBus.week_advanced.emit(campaign.week)

	# TimeSystem owns the phase sequence: it runs the scheduled work each phase
	# (design doc §18 "TimeSystem ... triggers scheduled events").
	OperationSystem.resolve_due(campaign)
	if campaign.phase == Phase.RESOLUTION:
		ResolutionSystem.resolve_week(campaign)
	if campaign.phase == Phase.EVENING:
		OperationSystem.decay_evidence(campaign)

	EventBus.phase_advanced.emit(campaign.week, campaign.phase)

	if _hard_fail(campaign):
		_end(campaign, &"exposed_fraud")
	elif campaign.week > campaign.total_weeks:
		_end(campaign, &"scenario_complete")

	return not campaign.ended

## Convenience: run to the end of the current week.
static func advance_to_next_week(campaign: Campaign) -> void:
	var guard := 0
	while not campaign.ended and campaign.phase != 0 and guard < PHASE_COUNT + 1:
		advance_phase(campaign)
		guard += 1
	if not campaign.ended:
		advance_phase(campaign)  # step into phase 0 of the next week

static func _begin_week(campaign: Campaign) -> void:
	var refill := 3
	if ContentDB.scenario != null:
		refill = ContentDB.scenario.action_points_per_week
	campaign.company.action_points = refill
	EventBus.resources_changed.emit(campaign.company.snapshot())

static func _hard_fail(campaign: Campaign) -> bool:
	var limit := 100
	if ContentDB.scenario != null:
		limit = ContentDB.scenario.lose_suspicion
	return campaign.company.suspicion >= limit

static func _end(campaign: Campaign, ending_id: StringName) -> void:
	campaign.ended = true
	campaign.ending_id = ending_id
	EventBus.scenario_ended.emit(ending_id)
