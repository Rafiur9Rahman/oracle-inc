class_name ContentDB
extends RefCounted
## Read-only registry of all authored content, indexed by StringName id.
##
## Not an autoload: call ContentDB.ensure_loaded() once at boot (and in tests).
## Systems query with ContentDB.outcome(id) etc. Every cross-reference between
## content files is checked by validate(); failures land in ContentDB.errors
## with the offending id and file, and the game surfaces them rather than
## crashing later on a null.

const LIBRARIES := {
	&"outcomes": "res://data/prophecies/outcomes.tres",
	&"subjects": "res://data/prophecies/subjects.tres",
	&"deadlines": "res://data/prophecies/deadlines.tres",
	&"conditions": "res://data/prophecies/conditions.tres",
	&"symbols": "res://data/prophecies/symbols.tres",
	&"confidence": "res://data/prophecies/confidence.tres",
	&"templates": "res://data/prophecies/templates.tres",
	&"clients": "res://data/clients/clients.tres",
	&"operations": "res://data/operations/operations.tres",
	&"events": "res://data/events/events.tres",
	&"office_tiers": "res://data/office/office_tiers.tres",
	&"endings": "res://data/endings/endings.tres",
}
const SCENARIO_PATH := "res://data/scenario/lantern_market.tres"

static var _loaded: bool = false
static var _index: Dictionary = {}          ## bucket StringName -> { id -> Resource }
static var scenario: ScenarioDef = null
static var errors: Array[String] = []

# --- Loading -------------------------------------------------------------

static func ensure_loaded(force: bool = false) -> void:
	if _loaded and not force:
		return
	_index.clear()
	errors.clear()
	scenario = null

	for bucket in LIBRARIES:
		_index[bucket] = {}
		var path: String = LIBRARIES[bucket]
		var lib := load(path) as ContentLibrary
		if lib == null:
			errors.append("[%s] missing or not a ContentLibrary: %s" % [bucket, path])
			continue
		for entry in lib.entries:
			if entry == null:
				errors.append("[%s] null entry in %s" % [bucket, path])
				continue
			var id: StringName = entry.get(&"id")
			if id == null or String(id).is_empty():
				errors.append("[%s] entry with no id in %s" % [bucket, path])
				continue
			if _index[bucket].has(id):
				errors.append("[%s] duplicate id '%s' in %s" % [bucket, id, path])
			_index[bucket][id] = entry

	scenario = load(SCENARIO_PATH) as ScenarioDef
	if scenario == null:
		errors.append("[scenario] missing or wrong type: %s" % SCENARIO_PATH)

	validate()
	_loaded = true

# --- Queries -------------------------------------------------------------

static func _lookup(bucket: StringName, id: StringName) -> Resource:
	var b: Dictionary = _index.get(bucket, {})
	return b.get(id, null)

static func outcome(id: StringName) -> OutcomeDef:      return _lookup(&"outcomes", id) as OutcomeDef
static func subject(id: StringName) -> SubjectDef:      return _lookup(&"subjects", id) as SubjectDef
static func deadline(id: StringName) -> DeadlineDef:    return _lookup(&"deadlines", id) as DeadlineDef
static func condition(id: StringName) -> ConditionDef:  return _lookup(&"conditions", id) as ConditionDef
static func symbol(id: StringName) -> SymbolDef:        return _lookup(&"symbols", id) as SymbolDef
static func confidence(id: StringName) -> ConfidenceDef: return _lookup(&"confidence", id) as ConfidenceDef
static func template(id: StringName) -> ProphecyTemplateDef: return _lookup(&"templates", id) as ProphecyTemplateDef
static func client(id: StringName) -> ClientDef:        return _lookup(&"clients", id) as ClientDef
static func operation(id: StringName) -> OperationDef:  return _lookup(&"operations", id) as OperationDef
static func event(id: StringName) -> EventDef:          return _lookup(&"events", id) as EventDef
static func office_tier(id: StringName) -> OfficeTierDef: return _lookup(&"office_tiers", id) as OfficeTierDef
static func ending(id: StringName) -> EndingDef: return _lookup(&"endings", id) as EndingDef

static func ids(bucket: StringName) -> Array:
	return (_index.get(bucket, {}) as Dictionary).keys()

static func all(bucket: StringName) -> Array:
	return (_index.get(bucket, {}) as Dictionary).values()

# --- Validation -------------------------------------------------------------

static func validate() -> Array[String]:
	_require_nonempty(&"confidence")
	_require_nonempty(&"templates")
	if _lookup(&"office_tiers", &"market_stall") == null:
		errors.append("[office_tiers] the starting tier 'market_stall' is missing")
	for required in [&"trusted_oracle", &"exposed_fraud", &"forgotten_street_teller", &"bankrupt"]:
		if _lookup(&"endings", required) == null:
			errors.append("[endings] required ending '%s' is missing" % required)

	for t: ProphecyTemplateDef in all(&"templates"):
		_ref(&"templates", t.id, &"subjects", t.subject_id, "subject_id")
		_ref(&"templates", t.id, &"outcomes", t.outcome_id, "outcome_id")
		for d in t.permitted_deadlines:
			_ref(&"templates", t.id, &"deadlines", d, "permitted_deadlines")
		for c in t.permitted_conditions:
			_ref(&"templates", t.id, &"conditions", c, "permitted_conditions")
		for s in t.permitted_symbols:
			_ref(&"templates", t.id, &"symbols", s, "permitted_symbols")

	for cl: ClientDef in all(&"clients"):
		if cl.requestable_templates.is_empty():
			errors.append("[clients] '%s' has no requestable_templates" % cl.id)
		for tid in cl.requestable_templates:
			_ref(&"clients", cl.id, &"templates", tid, "requestable_templates")

	if scenario != null:
		for row in scenario.appearance_schedule:
			for cid in (row.get("clients", []) as Array):
				if _lookup(&"clients", StringName(cid)) == null:
					errors.append("[scenario] week %s references unknown client '%s'" % [row.get("week", "?"), cid])

	return errors

static func _require_nonempty(bucket: StringName) -> void:
	if all(bucket).is_empty():
		errors.append("[%s] library is empty" % bucket)

static func _ref(from_bucket: StringName, from_id: StringName, to_bucket: StringName, to_id: StringName, field: String) -> void:
	if String(to_id).is_empty():
		return
	if _lookup(to_bucket, to_id) == null:
		errors.append("[%s] '%s' .%s -> unknown %s id '%s'" % [from_bucket, from_id, field, to_bucket, to_id])
