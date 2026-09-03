extends RefCounted
## M1: ContentDB loads the authored content cleanly, has the expected shape,
## and flags broken id references with a useful message.

var failures: Array[String] = []

func run() -> Array[String]:
	failures.clear()
	_loads_without_errors()
	_expected_counts()
	_invalid_reference_is_detected()
	return failures

func _check(cond: bool, msg: String) -> void:
	if not cond:
		failures.append(msg)

func _loads_without_errors() -> void:
	ContentDB.ensure_loaded(true)
	_check(ContentDB.errors.is_empty(),
		"authored content has validation errors: " + "; ".join(ContentDB.errors))

func _expected_counts() -> void:
	ContentDB.ensure_loaded()
	_check(ContentDB.all(&"templates").size() == 10,
		"expected 10 prophecy templates, found %d" % ContentDB.all(&"templates").size())
	_check(ContentDB.all(&"confidence").size() == 4, "expected 4 confidence levels")
	_check(ContentDB.all(&"operations").size() == 4, "expected 4 operations")
	_check(ContentDB.all(&"clients").size() == 5, "expected 5 clients")
	_check(ContentDB.client(&"mara_venn") != null, "client mara_venn missing")
	_check(ContentDB.client(&"elian_rook") != null, "client elian_rook missing")
	_check(ContentDB.scenario != null and ContentDB.scenario.weeks == 7, "scenario missing or not 7 weeks")

func _invalid_reference_is_detected() -> void:
	ContentDB.ensure_loaded(true)
	# Inject a template that points at an outcome that does not exist, re-run
	# validation, then restore. (_index access: same-class test, foundation-level.)
	var bad := ProphecyTemplateDef.new()
	bad.id = &"__bad_template__"
	bad.subject_id = &"mara_venn"
	bad.outcome_id = &"outcome_that_does_not_exist"
	ContentDB._index[&"templates"][bad.id] = bad
	ContentDB.errors.clear()
	ContentDB.validate()
	var flagged := ContentDB.errors.any(func(e: String) -> bool:
		return e.contains("outcome_that_does_not_exist"))
	ContentDB._index[&"templates"].erase(bad.id)
	ContentDB.ensure_loaded(true)
	_check(flagged, "validate() did not flag a template referencing an unknown outcome_id")
