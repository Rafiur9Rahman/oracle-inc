class_name ConfidenceDef
extends Resource
## How strongly the oracle states the prophecy (design doc §5.3).
## possibility -> omen -> certain -> sacred proclamation.

@export var id: StringName
@export var display: String
@export var rank: int = 0                      ## 0..3, ascending boldness
@export var reward_mult: float = 1.0
@export var credibility_gain: int = 2          ## applied on an exact success
@export var credibility_loss: int = 3          ## positive magnitude, applied on failure
@export var exposure_mult: float = 1.0
@export_range(-0.3, 0.3) var flexibility_mod: float = 0.0  ## vague adds, certain removes
