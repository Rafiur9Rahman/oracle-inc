class_name DeadlineDef
extends Resource
## The time window a prophecy commits to.

@export var id: StringName
@export var display: String                          ## "before the next market day"
@export var phases_ahead: int = 6                    ## 6 phases == 1 week
@export_range(0.0, 1.0) var specificity: float = 0.5  ## tighter window -> higher
