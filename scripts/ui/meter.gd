extends HBoxContainer
## A labelled 0..1 bar with a band word. Used for the prophecy reading.

func set_row(label: String, value01: float, band: String) -> void:
	%Name.text = label
	%Bar.value = clampf(value01, 0.0, 1.0) * 100.0
	%Band.text = band
