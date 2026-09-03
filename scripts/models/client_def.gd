class_name ClientDef
extends Resource
## A person who commissions a prophecy. M1 uses wealth / trust / traits /
## vagueness_tolerance for scoring; motives, secrets and arcs arrive in M3.

@export var id: StringName
@export var display_name: String
@export var occupation: String
@export var district: StringName = &"lantern_market"
@export var faction: StringName = &""
@export var wealth: int = 3                          ## 1..5 budget tier
@export_range(0.0, 1.0) var trust: float = 0.4       ## belief in the oracle
@export_range(0.0, 1.0) var courage: float = 0.5
@export_range(0.0, 1.0) var greed: float = 0.5
@export_range(0.0, 1.0) var scepticism: float = 0.5
@export_range(0.0, 1.0) var vagueness_tolerance: float = 0.5  ## high = accepts vague; low = wants specifics
@export var requestable_templates: Array[StringName] = []  ## which templates this client may bring
@export_multiline var public_request: String = ""
