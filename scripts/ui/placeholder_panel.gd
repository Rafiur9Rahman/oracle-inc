extends Control
## Fills a ledger tab that is not implemented yet. Clearly labelled.

const ARRIVES := {
	&"prophecies": "Milestone 4 — the prophecy builder",
	&"city": "Milestone 5 — operations & the city map",
	&"company": "Milestone 5–6 — finances, staff, evidence",
	&"archive": "Milestone 6 — resolved prophecies & their breakdowns",
}

func set_tab(tab_id: StringName) -> void:
	%Title.text = String(tab_id).capitalize()
	%Detail.text = "Arrives in " + str(ARRIVES.get(tab_id, "a later milestone")) + "."
