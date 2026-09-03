class_name ProphecyInstance
extends RefCounted
## A prophecy the player has constructed. Runtime state, fully serialisable.
## Component fields hold content ids (StringName); &"" means the slot is empty.

var id: StringName = &""
var template_id: StringName = &""
var client_id: StringName = &""
var subject_id: StringName = &""
var deadline_id: StringName = &""
var condition_id: StringName = &""
var symbol_id: StringName = &""
var confidence_id: StringName = &""

var status: StringName = &"draft"        ## draft / sealed / resolved
var created_week: int = 1
var due_week: int = 1
var operations: Array[StringName] = []   ## completed operation ids targeting this prophecy

var qualities: Dictionary = {}           ## last ProphecyQualities.to_dict()
var report: Dictionary = {}              ## ResolutionReport.to_dict() once resolved

func to_dict() -> Dictionary:
	return {
		"id": String(id),
		"template_id": String(template_id),
		"client_id": String(client_id),
		"subject_id": String(subject_id),
		"deadline_id": String(deadline_id),
		"condition_id": String(condition_id),
		"symbol_id": String(symbol_id),
		"confidence_id": String(confidence_id),
		"status": String(status),
		"created_week": created_week,
		"due_week": due_week,
		"operations": operations.map(func(s): return String(s)),
		"qualities": qualities.duplicate(true),
		"report": report.duplicate(true),
	}

static func from_dict(d: Dictionary) -> ProphecyInstance:
	var p := ProphecyInstance.new()
	p.id = StringName(d.get("id", ""))
	p.template_id = StringName(d.get("template_id", ""))
	p.client_id = StringName(d.get("client_id", ""))
	p.subject_id = StringName(d.get("subject_id", ""))
	p.deadline_id = StringName(d.get("deadline_id", ""))
	p.condition_id = StringName(d.get("condition_id", ""))
	p.symbol_id = StringName(d.get("symbol_id", ""))
	p.confidence_id = StringName(d.get("confidence_id", ""))
	p.status = StringName(d.get("status", "draft"))
	p.created_week = int(d.get("created_week", 1))
	p.due_week = int(d.get("due_week", 1))
	p.operations.assign((d.get("operations", []) as Array).map(func(s): return StringName(s)))
	p.qualities = (d.get("qualities", {}) as Dictionary).duplicate(true)
	p.report = (d.get("report", {}) as Dictionary).duplicate(true)
	return p
