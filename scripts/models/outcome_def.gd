class_name OutcomeDef
extends Resource
## A thing a prophecy can predict will happen.

@export var id: StringName
@export var display: String                       ## "the petition will be approved"
@export_range(0.0, 1.0) var base_probability: float = 0.4   ## natural chance, no interference
@export_range(0.0, 1.0) var drama: float = 0.3            ## public interest
@export_range(0.0, 1.0) var exposure_weight: float = 0.4  ## how traceable manipulating this is
@export var tags: Array[StringName] = []          ## district / faction / domain tags
