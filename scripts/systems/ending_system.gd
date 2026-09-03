class_name EndingSystem
extends RefCounted
## Decides whether and how the campaign ends. Pure read of a Campaign.

## Non-empty id => the campaign should end now (TimeSystem calls _end).
static func check(c: Campaign) -> StringName:
	var s := ContentDB.scenario

	if not String(c.flags.get("forced_ending", "")).is_empty():
		return StringName(c.flags["forced_ending"])

	var lose_suspicion := s.lose_suspicion if s != null else 100
	if c.company.suspicion >= lose_suspicion:
		return &"exposed_fraud"

	if int(c.flags.get("insolvent_weeks", 0)) >= 2:
		return &"bankrupt"

	if c.week > c.total_weeks:
		var win_cred := s.win_credibility if s != null else 45
		var win_max_susp := s.win_max_suspicion if s != null else 60
		if c.company.credibility >= win_cred and c.company.suspicion < win_max_susp:
			return &"trusted_oracle"
		return &"forgotten_street_teller"

	return &""

## TimeSystem calls this each Evening.
static func track_insolvency(c: Campaign) -> void:
	if c.company.coin < -40:
		c.flags["insolvent_weeks"] = int(c.flags.get("insolvent_weeks", 0)) + 1
	else:
		c.flags["insolvent_weeks"] = 0
