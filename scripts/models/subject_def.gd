class_name SubjectDef
extends Resource
## Who or what a prophecy is about.

@export var id: StringName
@export var display: String                        ## "Mara Venn", "the grain market"
@export var kind: StringName = &"person"           ## person / place / institution / market
@export_range(0.0, 1.0) var prominence: float = 0.3  ## public visibility -> drama, exposure
