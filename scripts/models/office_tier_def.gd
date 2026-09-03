class_name OfficeTierDef
extends Resource
## An office tier (design doc §11). The slice ships two: market_stall (start) and
## back_room_parlour (the one upgrade, wired in M7).

@export var id: StringName
@export var display: String
@export var appointment_slots: int = 1   ## clients you can actively serve at once
@export var staff_slots: int = 0
@export var upgrade_cost: int = 0        ## coin to move up to this tier
@export_multiline var description: String = ""
