extends "res://game/scripts/ui/ledger_dialog.gd"
## Economy, confirmation and recovery stay on the existing modal path.


func open_page(key: String, state: Dictionary, rules: Dictionary, lines: Array = []) -> void:
	super.open_page(key, state, rules, lines)
	if key == "pause":
		_lines = ["WASD 或方向键走动，靠近田块。", "1–4 选工具，按 E 或空格干活。",
			"Tab 打开手账，方向键选择，回车确认。"]
