extends Node
## Small visual flourishes. Every one is a no-op when Settings.reduced_motion is
## on, so screens can call these unconditionally.

func fade_in(node: CanvasItem, duration: float = 0.22) -> void:
	if node == null:
		return
	if Settings.reduced_motion or not node.is_inside_tree():
		node.modulate.a = 1.0
		return
	node.modulate.a = 0.0
	var t := node.create_tween()
	t.tween_property(node, "modulate:a", 1.0, duration)

func pulse(node: Control, amount: float = 1.05, duration: float = 0.2) -> void:
	if node == null or Settings.reduced_motion or not node.is_inside_tree():
		return
	node.pivot_offset = node.size * 0.5
	var t := node.create_tween()
	t.tween_property(node, "scale", Vector2.ONE * amount, duration * 0.4)
	t.tween_property(node, "scale", Vector2.ONE, duration * 0.6)

func flash(node: CanvasItem, color: Color = Color(0.8392, 0.6588, 0.2941), duration: float = 0.3) -> void:
	if node == null or Settings.reduced_motion or not node.is_inside_tree():
		return
	var t := node.create_tween()
	t.tween_property(node, "modulate", color, duration * 0.3)
	t.tween_property(node, "modulate", Color.WHITE, duration * 0.7)
