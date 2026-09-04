extends Node
## Headless test runner.
##   godot --headless res://tests/run_all.tscn
## Exit code 0 = all passed, 1 = one or more failures.
##
## Runs as a scene (not --script) so project autoloads are available to tests.

const SUITES: Array[String] = [
	"res://tests/test_foundations.gd",
	"res://tests/test_content.gd",
	"res://tests/test_prophecy.gd",
	"res://tests/test_resources.gd",
	"res://tests/test_time.gd",
	"res://tests/test_appointments.gd",
	"res://tests/test_builder.gd",
	"res://tests/test_operations.gd",
	"res://tests/test_resolution.gd",
	"res://tests/test_endgame.gd",
	"res://tests/test_save.gd",
	"res://tests/test_playthrough.gd",
	"res://tests/test_exploration.gd",
	"res://tests/test_ledger_overlay.gd",
	"res://tests/test_navigation.gd",
	"res://tests/test_client_lifecycle.gd",
	"res://tests/test_informant.gd",
	"res://tests/test_field_sites.gd",
	"res://tests/test_town_rites.gd",
	"res://tests/test_export_readiness.gd",
]

func _ready() -> void:
	var all_failures: Array[String] = []

	for path in SUITES:
		var script := load(path) as GDScript
		var suite: Object = script.new()
		# `await` returns a plain value straight through and waits on a coroutine,
		# so suites may be sync or async.
		var failures: Array = await suite.run()
		var label := "PASS" if failures.is_empty() else "FAIL"
		print("[%s] %s  (%d failure(s))" % [label, path.get_file(), failures.size()])
		for msg in failures:
			all_failures.append("%s :: %s" % [path.get_file(), msg])

	print("--------")
	if all_failures.is_empty():
		print("ALL SUITES PASSED")
	else:
		print("FAILURES:")
		for msg in all_failures:
			print("  - " + msg)

	get_tree().quit(0 if all_failures.is_empty() else 1)
