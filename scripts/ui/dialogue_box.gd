extends Control
## Bottom-of-screen parchment dialogue. Holds a &"dialogue" movement lock while
## open. Advances / closes on the interact key. Uses _input so it consumes the
## key before the player controller sees it.

var _pages: PackedStringArray = []
var _page := 0

func _ready() -> void:
	hide()
	EventBus.dialogue_requested.connect(_open)

func _open(lines: PackedStringArray, speaker: String) -> void:
	_pages = lines if lines.size() > 0 else PackedStringArray([""])
	_page = 0
	%Speaker.text = speaker
	%Speaker.visible = not speaker.is_empty()
	_render()
	show()
	Fx.fade_in(self, 0.12)
	ExplorationSystem.push_lock(&"dialogue")

func _input(event: InputEvent) -> void:
	if not visible:
		return
	if event.is_action_pressed(&"interact") or event.is_action_pressed(&"pause_menu"):
		_advance()
		get_viewport().set_input_as_handled()

func _render() -> void:
	%Text.text = _pages[_page]
	%Hint.text = "  ▾ more" if _page < _pages.size() - 1 else "  ▾ close"

func _advance() -> void:
	_page += 1
	if _page >= _pages.size():
		hide()
		ExplorationSystem.pop_lock(&"dialogue")
		EventBus.dialogue_dismissed.emit()
	else:
		_render()
