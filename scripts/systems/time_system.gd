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

	# Activity since the last phase (an event choice, a late resolution) may
	# already have ended the campaign.
	if _check_ending(campaign):
		return false

	campaign.phase += 1
	if campaign.phase >= PHASE_COUNT:
		campaign.phase = 0
		campaign.week += 1
		_begin_week(campaign)
		EventBus.week_advanced.emit(campaign.week)

	if _check_ending(campaign):  # e.g. week rolled past the last week
		return false

	# TimeSystem owns the phase sequence: it runs the scheduled work each phase
	# (design doc §18 "TimeSystem ... triggers scheduled events").
	if campaign.phase == Phase.MORNING_INTELLIGENCE:
		EventSystem.tick(campaign)
	OperationSystem.resolve_due(campaign)
	if campaign.phase == Phase.RESOLUTION:
		ResolutionSystem.resolve_week(campaign)
	if campaign.phase == Phase.EVENING:
		StaffSystem.run_evening(campaign)
		OperationSystem.decay_evidence(campaign)
		EndingSystem.track_insolvency(campaign)

	EventBus.phase_advanced.emit(campaign.week, campaign.phase)
	_check_ending(campaign)
	return not campaign.ended

## Public: the office calls this after resolving an event so a fatal choice
## ends the campaign immediately.
static func check_ending(campaign: Campaign) -> void:
	_check_ending(campaign)

static func _check_ending(campaign: Campaign) -> bool:
	if campaign.ended:
		return true
	var ending := EndingSystem.check(campaign)
	if String(ending).is_empty():
		return false
	_end(campaign, ending)
	return true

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

static func _end(campaign: Campaign, ending_id: StringName) -> void:
	if campaign.ended:
		return
	campaign.ended = true
	campaign.ending_id = ending_id
	EventBus.scenario_ended.emit(ending_id)
