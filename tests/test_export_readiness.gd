extends RefCounted
## M10: cheap checks that stand in for "would this export cleanly" — every
## scene and content file loads, the main scene resolves, content validates.

var failures: Array[String] = []

func run() -> Array[String]:
	failures.clear()
	_main_scene_resolves()
	_every_scene_loads()
	_every_content_file_loads()
	_content_validates_clean()
	return failures

func _check(cond: bool, msg: String) -> void:
	if not cond:
		failures.append(msg)

func _walk(dir_path: String, ext: String) -> Array:
	var out: Array = []
	var d := DirAccess.open(dir_path)
	if d == null:
		return out
	d.list_dir_begin()
	var name := d.get_next()
	while name != "":
		var full := dir_path.path_join(name)
		if d.current_is_dir():
			out.append_array(_walk(full, ext))
		elif name.ends_with(ext):
			out.append(full)
		name = d.get_next()
	return out

func _main_scene_resolves() -> void:
	var main := str(ProjectSettings.get_setting("application/run/main_scene", ""))
	_check(ResourceLoader.exists(main) and load(main) is PackedScene, "main scene does not load: %s" % main)

func _every_scene_loads() -> void:
	for path in _walk("res://scenes", ".tscn") + _walk("res://tools", ".tscn"):
		_check(load(path) is PackedScene, "scene failed to load: %s" % path)

func _every_content_file_loads() -> void:
	for path in _walk("res://data", ".tres"):
		_check(load(path) != null, "content resource failed to load: %s" % path)

func _content_validates_clean() -> void:
	ContentDB.ensure_loaded(true)
	_check(ContentDB.errors.is_empty(), "ContentDB validation errors: %s" % "; ".join(ContentDB.errors))
