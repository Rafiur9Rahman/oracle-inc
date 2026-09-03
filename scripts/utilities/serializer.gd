class_name Serializer
extends RefCounted
## Coerces runtime values to JSON-native primitives and back.
##
## Contract: a model's to_dict() SHOULD already return JSON-native values. This
## class is the single defensive net + the one place non-native conversions are
## defined, so save files stay readable and diffable.
##
## Handled specially:
##   StringName        -> String
##   Vector2 / Vector2i -> {"__t": "v2", "x": .., "y": ..}
##   Color             -> "#rrggbbaa"
## Everything else passes through. After JSON parse, integers may return as
## floats — callers that need ints must cast (int(...)).

static func to_primitive(value: Variant) -> Variant:
	match typeof(value):
		TYPE_DICTIONARY:
			var out: Dictionary = {}
			for k in value:
				out[str(k)] = to_primitive(value[k])
			return out
		TYPE_ARRAY:
			var arr: Array = []
			for item in value:
				arr.append(to_primitive(item))
			return arr
		TYPE_STRING_NAME:
			return String(value)
		TYPE_VECTOR2, TYPE_VECTOR2I:
			return {"__t": "v2", "x": value.x, "y": value.y}
		TYPE_COLOR:
			return "#" + (value as Color).to_html()
		_:
			return value

static func from_primitive(value: Variant) -> Variant:
	match typeof(value):
		TYPE_DICTIONARY:
			if value.get("__t") == "v2":
				return Vector2(value.get("x", 0), value.get("y", 0))
			var out: Dictionary = {}
			for k in value:
				out[k] = from_primitive(value[k])
			return out
		TYPE_ARRAY:
			var arr: Array = []
			for item in value:
				arr.append(from_primitive(item))
			return arr
		_:
			return value
