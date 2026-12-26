extends "res://game/scripts/ui/farm_hud.gd"
## A light overlay while walking. Only the open book owns the full input surface.

const KEYCAP := preload("res://assets/placeholders/v020/ph_interact_keycap.png")
const BOOK_KEYS := ["shop", "order", "expansion", "day"]
var book_open := false
var _at_top := false
var _rack_y := 457


func setup(paint: Paint, farm: Farm) -> void:
	super.setup(paint, farm)
	add_button("ledger", Rect2(754, 15, 112, 37), "手账  Tab", "primary")
	set_book(false)


func set_book(value: bool) -> void:
	book_open = value
	mouse_filter = MOUSE_FILTER_STOP if value else MOUSE_FILTER_IGNORE
	for key: String in BOOK_KEYS:
		buttons[key].visible = value
	for key: String in TOOL_ACTIONS:
		buttons[key].visible = not value
	buttons.ledger.caption = "收起" if value else "手账  Tab"
	buttons.ledger.size.x = 72 if value else 112
	buttons.ledger.style = "paper" if value else "primary"
	_position_buttons()
	set_cursor("shop" if value else "")
	queue_redraw()


func _position_buttons() -> void:
	var y := 357 if _at_top else 15
	buttons.ledger.position = Vector2(631, 40) if book_open else Vector2(754, y)
	buttons.pause.position = Vector2(848, 40) if book_open else Vector2(877, y + 1)
	for i in TOOL_ACTIONS.size():
		buttons[TOOL_ACTIONS[i]].position = Vector2(233 + 126 * i, _rack_y + 12)


func avoid_player(screen_y: float) -> void:
	# At camera limits the boots are no longer centered. Keep the hat and feet in view.
	var top := screen_y < 166
	var rack_y := 118 if screen_y > 442 else 457
	if top != _at_top or rack_y != _rack_y:
		_at_top = top
		_rack_y = rack_y
		_position_buttons()
		queue_redraw()


func _draw() -> void:
	if _snapshot.is_empty():
		return
	if book_open:
		draw_rect(Rect2(0, 0, 960, 540), Color("291e1759"))
	_draw_balances(356 if _at_top else 14)
	if book_open:
		_draw_book()
	else:
		skin.timber(self, Rect2(221, _rack_y, 518, 73))
		_draw_prompt(413 if _at_top else 69)


func _draw_balances(y: int) -> void:
	var economy: Dictionary = _snapshot.economy
	var icons := ["day", "coin", "seed", "radish"]
	var labels := ["第 %d 天" % _snapshot.time.day, str(economy.gold) + " 金",
		str(economy.items[_rules.seed.item_id]) + " 种子", str(economy.items[_rules.crop.crop_id]) + " 萝卜"]
	skin.bevel(self, Rect2(15, y, 468, 41), Paint.PAPER, Paint.EDGE)
	for i in icons.size():
		var x := 22 + 115 * i
		if i > 0:
			draw_rect(Rect2(x - 4, y + 9, 2, 22), Color("dab47b"))
		skin.icon(self, icons[i], Rect2(x, y + 4, 32, 32))
		skin.text(self, labels[i], Rect2(x + 32, y, 76, 39), 16, Paint.GREEN if i == 0 else Paint.INK, true)


func _draw_prompt(y: int) -> void:
	var text := "WASD / 方向键走近田块，按 E 或空格干活"
	var tint := Paint.CREAM
	var keycap := false
	if not _busy.is_empty():
		text = _busy
	elif not _status.is_empty():
		text = _status
		tint = Color("ffbca0") if _error else Paint.CREAM
	elif _farm.selected.x >= 0:
		if _farm.tiles[_farm.tile_key(_farm.selected)].unlocked:
			keycap = true
			text = "或空格  ·  %s     %s" % [TOOL_TEXT[_tool], _farm.describe()]
		else:
			text = "这块地还没开放，按 Tab 查看扩建农田。"
	var width := 334 if keycap else clampi(text.length() * 15 + 40, 215, 440)
	var x := floori((960 - width) * 0.5)
	skin.cut(self, Rect2(x, y, width, 35), Color("38281cec"), 6)
	if keycap:
		draw_texture(KEYCAP, Vector2(x + 10, y + 1))
		skin.text(self, "E", Rect2(x + 10, y, 32, 33), 17, Paint.INK, true)
		x += 40
		width -= 40
	skin.text(self, text, Rect2(x + 7, y, width - 14, 35), 15, tint, true)


func _draw_book() -> void:
	skin.paper(self, Rect2(601, 17, 344, 501))
	for y in [66, 96, 251, 281, 440, 470]:
		skin.bevel(self, Rect2(593, y - 2, 27, 10), Color("d59854"), Color("70462e"), 1)
	skin.text(self, "农场手账", Rect2(707, 33, 137, 46), 22, Paint.GREEN, true)
	skin.seam(self, 631, 86, 282)
	var summary := "浇过水再结束今天，过日 %d 次可收获。" % _rules.crop.growth_days
	if _farm.mature:
		summary = "有萝卜成熟了！用 4 号工具收获。"
	elif _farm.dry:
		summary = "还有萝卜没浇水，今天不会长大。"
	elif _snapshot.economy.items[_rules.crop.crop_id] > 0:
		summary = "萝卜可以交订单，也可以拿去小铺卖。"
	skin.text(self, "第 %d 天  ·  已开放 %d 格田" % [_snapshot.time.day,
		_farm.mature + _farm.dry + _farm.wet + _farm.unprepared + _farm.prepared],
		Rect2(632, 96, 282, 31), 18, Paint.GREEN, true)
	skin.text(self, summary, Rect2(632, 129, 282, 31), 15, Paint.INK)
	var info := "%d 格已浇水  ·  %d 格待浇  ·  %d 格成熟" % [_farm.wet, _farm.dry, _farm.mature]
	skin.seam(self, 631, 381, 282)
	skin.text(self, info, Rect2(629, 383, 286, 25), 14, Paint.FADED)
	skin.text(self, "方向键选择  ·  回车确认  ·  Esc 返回", Rect2(627, 468, 290, 30), 15, Paint.FADED)
