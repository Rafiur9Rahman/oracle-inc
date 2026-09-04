class_name TownRiteSystem
extends RefCounted
## Town rites (M20c): the two things you can do to a sealed prophecy that are
## not operations — asking the temple for a reading, and proclaiming it in the
## square.
##
## HOW THESE DIFFER FROM FIELD SITES. A field site runs an OperationDef: it
## costs coin, it can fail, and it leaves evidence someone could follow back to
## you. A rite is social. It costs no coin and leaves no evidence, it cannot
## fail, and it changes not whether the prophecy comes true but how the city
## reads the result:
##
##   temple_reading      Sister Calyx's rival interpretation widens what counts
##                       as fulfilment. A near-miss lands as "interpretive"
##                       instead of "exact"; an outright miss can land as
##                       "partial" instead of "fail". (Design doc §5.5, and the
##                       Temple Ward's "rival interpretations of fate".)
##   square_proclamation You read it aloud where the district hears. The
##                       credibility and suspicion the verdict pays out are
##                       amplified — in BOTH directions. This is the one that
##                       can hurt you.
##
## Neither touches the probability, so neither can be used to quietly buy a
## better roll; they change the consequences, which is the honest lever for a
## company whose product is public prediction.
##
## Pure logic on a Campaign. Rites live in flags["rites"] as
##   { prophecy_id_string: [rite_id_string, ...] }
## so they round-trip through the save as plain JSON.

## How much room to interpret one temple reading buys. TUNING.
const TEMPLE_INTERPRETIVE_AID := 0.25
## How loudly the square repeats a verdict. Applies to credibility AND
## suspicion, so a proclaimed failure is worse than a quiet one. TUNING.
const SQUARE_PUBLICITY := 1.6

const RITES := {
	&"temple_reading": {
		"location": &"civic_temple_quarter",
		"title": "The Temple of the Turning Sky",
		"prompt": "Ask Sister Calyx for a reading",
		"blurb": "Sister Calyx listens without comment, then tells you what she would say if she were asked publicly. Her reading is not yours. It is close enough that both could be true of the same morning.",
		"action": "Ask for her reading",
		"effect": "Widens what can count as fulfilment. A near-miss is read as interpretive rather than exact; a miss can still be read as partial.",
		"coin_cost": 0,
		"insight_cost": 2,
		"action_cost": 1,
	},
	&"square_proclamation": {
		"location": &"central_square",
		"title": "The celestial basin",
		"prompt": "Proclaim it at the basin",
		"blurb": "The basin carries a voice further than it should. Say it here and the district repeats it by evening — accurately, if you are lucky.",
		"action": "Say it aloud",
		"effect": "The city hears how this one ends. Credibility and suspicion from the verdict are both amplified, whichever way it falls.",
		"coin_cost": 0,
		"insight_cost": 0,
		"action_cost": 1,
	},
}

static func rite(rite_id: StringName) -> Dictionary:
	return RITES.get(rite_id, {})

static func exists(rite_id: StringName) -> bool:
	return RITES.has(rite_id)

## Sealed prophecies still awaiting resolution — the only ones a rite can touch.
static func eligible_prophecies(c: Campaign) -> Array:
	return c.prophecies.filter(func(p: ProphecyInstance) -> bool: return p.status == &"sealed")

static func _all(c: Campaign) -> Dictionary:
	var raw: Variant = c.flags.get("rites", {})
	return raw as Dictionary if raw is Dictionary else {}

static func rites_on(c: Campaign, prophecy_id: StringName) -> Array:
	return _all(c).get(String(prophecy_id), [])

static func has_rite(c: Campaign, prophecy_id: StringName, rite_id: StringName) -> bool:
	return rites_on(c, prophecy_id).has(String(rite_id))

static func can_perform(c: Campaign, rite_id: StringName, prophecy_id: StringName) -> Dictionary:
	var r := rite(rite_id)
	if r.is_empty():
		return {"ok": false, "reason": "unknown rite"}
	if c.ended:
		return {"ok": false, "reason": "the scenario has ended"}
	if has_rite(c, prophecy_id, rite_id):
		return {"ok": false, "reason": "already done for this prophecy"}
	var insight_cost := int(r.get("insight_cost", 0))
	if c.company.insight < insight_cost:
		return {"ok": false, "reason": "need %d insight" % insight_cost}
	if not c.company.can_afford(int(r.get("coin_cost", 0)), int(r.get("action_cost", 0))):
		return {"ok": false, "reason": "need the action to spare"}
	return {"ok": true, "reason": ""}

## Perform the rite. Returns false if it is not allowed.
static func perform(c: Campaign, rite_id: StringName, prophecy_id: StringName) -> bool:
	if not can_perform(c, rite_id, prophecy_id)["ok"]:
		return false
	var r := rite(rite_id)
	# Coin and action points are atomic together; insight is checked above and
	# debited after, so a half-paid rite is not possible.
	if not c.spend(int(r.get("coin_cost", 0)), int(r.get("action_cost", 0))):
		return false
	var insight_cost := int(r.get("insight_cost", 0))
	if insight_cost > 0:
		c.grant({"insight": -insight_cost})

	var all := _all(c)
	var on: Array = all.get(String(prophecy_id), [])
	on.append(String(rite_id))
	all[String(prophecy_id)] = on
	c.flags["rites"] = all
	EventBus.town_rite_performed.emit(rite_id, prophecy_id)
	return true

# --- what resolution asks for -------------------------------------------

## Extra room to interpret, from any temple reading standing behind this one.
static func interpretive_aid(c: Campaign, prophecy_id: StringName) -> float:
	return TEMPLE_INTERPRETIVE_AID if has_rite(c, prophecy_id, &"temple_reading") else 0.0

## How loudly the verdict is repeated. 1.0 when nobody was told.
static func publicity(c: Campaign, prophecy_id: StringName) -> float:
	return SQUARE_PUBLICITY if has_rite(c, prophecy_id, &"square_proclamation") else 1.0
