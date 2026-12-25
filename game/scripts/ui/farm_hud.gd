extends "res://game/scripts/ui/button_page.gd"
## The ledger stays on the right. The left play field is mouse-transparent except for buttons.

const Farm := preload("res://game/scripts/gameplay/farm_view.gd")
const TOOL_TEXT := ["锄地", "播种", "浇水", "收获"]
const TOOL_ACTIONS := ["tool_till", "tool_plant", "tool_water", "tool_harvest"]
const TOOL_HINT := ["翻松生土，准备下种", "每格种一粒白萝卜", "浇过水，过日才会长", "拔起成熟的白萝卜"]

var _farm: Farm
var _snapshot := {}
var _rules := {}
var _tool := 0
var _status := ""
var _error := false
var _busy := ""
var _age := 0.0


func setup(paint: Paint, farm: Farm) -> void:
	skin = paint
	_farm = farm
	mouse_filter = MOUSE_FILTER_IGNORE
	for i in range(4):
		var button := add_button(TOOL_ACTIONS[i], Rect2(46 + i * 126, 463, 116, 52), TOOL_TEXT[i], "tool", TOOL_ACTIONS[i])
		button.shortcut_label = str(i + 1)
	add_button("shop", Rect2(631, 182, 284, 56), "村口小铺", "row", "shop")
	add_button("order", Rect2(631, 247, 284, 56), "邻里订单", "row", "order")
	add_button("expansion", Rect2(631, 312, 284, 56), "扩建农田", "row", "expansion")
	add_button("day", Rect2(631, 411, 284, 50), "结束今天", "sunset", "day")
	add_button("pause", Rect2(848, 41, 67, 34), "暂停")


func update_book(snapshot: Dictionary, rules: Dictionary, tool: int) -> void:
	_snapshot = snapshot
	_rules = rules
	_tool = tool
	var crop_count: int = snapshot.economy.items[rules.crop.crop_id]
	var order: Dictionary = rules.order
	var expansion: Dictionary = rules.expansion
	buttons.shop.detail = "种子 %d 金 / 粒  ·  萝卜 %d 金 / 份" % [rules.seed.seed_price, rules.crop.sell_price]
	if order.order_id in snapshot.orders.history:
		buttons.order.detail = "已交付，邻居送来了谢礼"
	else:
		buttons.order.detail = "白萝卜 %d / %d   ·   奖励 %d 金" % [mini(crop_count, order.quantity), order.quantity, order.reward_gold]
	if expansion.expansion_id in snapshot.farm.expansion.purchased_ids:
		buttons.expansion.detail = "已开齐，九格地都能种了"
	else:
		buttons.expansion.detail = "%d 金解锁 %d 格  ·  赠 %d 粒种子" % [expansion.cost, expansion.unlocks.size(), expansion.quantity]
	for key: String in buttons:
		buttons[key].chosen = key == TOOL_ACTIONS[tool]
		buttons[key].queue_redraw()
	queue_redraw()


func message(line: String = "", error: bool = false) -> void:
	_status = line
	_error = error
	_age = 3.8 if error else 2.3
	queue_redraw()


func pending(note: String) -> void:
	_busy = note
	queue_redraw()


func _process(delta: float) -> void:
	if _age > 0.0 and _busy.is_empty():
		_age -= delta
		if _age <= 0.0:
			_status = ""
			queue_redraw()


func _draw() -> void:
	if _snapshot.is_empty():
		return
	_draw_purse()
	_draw_journal()
	_draw_tools()


func _draw_purse() -> void:
	var e: Dictionary = _snapshot.economy
	skin.timber(self, Rect2(18, 12, 126, 42))
	skin.text(self, "一 亩 闲", Rect2(23, 13, 116, 37), 22, Paint.CREAM, true)
	var values := [e.gold, e.items[_rules.seed.item_id], e.items[_rules.crop.crop_id]]
	var captions := ["金", "种子", "萝卜"]
	var icons := ["coin", "seed", "radish"]
	var spans := [Rect2(154, 13, 160, 40), Rect2(324, 13, 120, 40), Rect2(454, 13, 120, 40)]
	for i in range(spans.size()):
		var box: Rect2 = spans[i]
		skin.bevel(self, box, Paint.PAPER)
		skin.icon(self, icons[i], Rect2(box.position.x + 5, 16, 32, 32))
		var label := str(values[i]) + " " + str(captions[i])
		skin.text(self, label, Rect2(box.position.x + 37, 13, box.size.x - 44, 38), 18, Paint.INK, true)


func _draw_journal() -> void:
	skin.paper(self, Rect2(601, 17, 344, 501))
	# Brass binding and a folded fabric bookmark.
	for y in [66, 96, 251, 281, 440, 470]:
		skin.cut(self, Rect2(611, y - 2, 12, 12), Color("77442b"))
		skin.bevel(self, Rect2(593, y - 2, 27, 10), Color("d59854"), Color("70462e"), 1)
	draw_rect(Rect2(813, 12, 19, 33), Color("a94529"))
	draw_rect(Rect2(816, 12, 13, 30), Color("dc7247"))
	for i in range(4):
		draw_rect(Rect2(813 + i * 3, 44, 4, 8 - i * 2), Color("a94529"))
		draw_rect(Rect2(828 - i * 3, 44, 4, 8 - i * 2), Color("a94529"))
	skin.icon(self, "day", Rect2(628, 38, 40, 40))
	skin.text(self, "第 %d 天" % _snapshot.time.day, Rect2(677, 34, 129, 43), 25, Paint.GREEN, true, HORIZONTAL_ALIGNMENT_LEFT)
	skin.seam(self, 631, 86, 282)
	var guide := _guide()
	skin.text(self, guide[0], Rect2(634, 94, 277, 28), 18, Paint.GREEN, true, HORIZONTAL_ALIGNMENT_LEFT)
	skin.text(self, guide[1], Rect2(634, 122, 277, 23), 15, Paint.INK, false, HORIZONTAL_ALIGNMENT_LEFT)
	var grid := _farm.selected
	var cell := "%d 行 %d 列  ·  %s" % [grid.y + 1, grid.x + 1, _farm.describe()]
	skin.text(self, cell, Rect2(634, 146, 277, 23), 14, Paint.FADED, false, HORIZONTAL_ALIGNMENT_LEFT)
	skin.seam(self, 631, 381, 282)
	var info := "%d 格已浇水  ·  %d 格待浇  ·  %d 格成熟" % [_farm.wet, _farm.dry, _farm.mature]
	skin.text(self, info, Rect2(629, 383, 286, 25), 14, Paint.FADED)
	var feedback := "按 Esc 暂停   ·   进度自动保存"
	var color := Paint.FADED
	if not _busy.is_empty():
		feedback = _busy
		color = Paint.GREEN
	elif not _status.is_empty():
		feedback = _status
		color = Paint.RED if _error else Paint.GREEN
	skin.text(self, feedback, Rect2(624, 469, 295, 29), 15, color, not _status.is_empty())


func _guide() -> Array:
	var economy: Dictionary = _snapshot.economy
	var seeds: int = economy.items[_rules.seed.item_id]
	var roots: int = economy.items[_rules.crop.crop_id]
	var first_order: bool = _rules.order.order_id in _snapshot.orders.active
	var can_expand: bool = _snapshot.farm.expansion.purchased_ids.is_empty() and economy.gold >= _rules.expansion.cost
	if roots >= _rules.max_stack:
		return ["菜篮满啦", "去村口小铺卖些萝卜，再来收获。"]
	if _farm.mature > 0:
		return ["萝卜熟了！", "按 4 选收获，点白萝卜装进菜篮。"]
	if first_order and roots >= _rules.order.quantity:
		return ["邻居在等白萝卜", "可交订单赚谢礼，多的拿去小铺卖。"]
	if _farm.dry > 0:
		return ["给萝卜浇浇水", "按 3 选浇水，点还没有水滴的苗。"]
	if can_expand and seeds <= _rules.max_stack - _rules.expansion.quantity:
		return ["攒够扩建的钱了", "点扩建农田，把最后一行也种满。"]
	if roots > 0 and _farm.wet == 0:
		return ["新鲜萝卜赶集去", "去村口小铺出售，再买些种子吧。"]
	if seeds > 0 and _farm.unprepared > 0:
		return ["先把地翻松", "按 1 选锄地，点击浅色田块翻土。"]
	if seeds > 0 and _farm.prepared > 0:
		return ["把种子种下去", "按 2 选播种，再点翻松的田块。"]
	if _farm.wet > 0:
		return ["今天浇好水了", "点结束今天，浇水过日 %d 次可收获。" % _rules.crop.growth_days]
	return ["再种一茬吧", "去村口小铺买种子，翻好的地可直接种。"]


func _draw_tools() -> void:
	skin.timber(self, Rect2(30, 450, 526, 77))
	for x in [35, 546]:
		draw_rect(Rect2(x, 483, 5, 6), Color("603625"))
		draw_rect(Rect2(x, 482, 4, 4), Color("efb65e"))
	var tip: String = TOOL_HINT[_tool]
	skin.cut(self, Rect2(178, 421, 228, 26), Color("473421ec"), 6)
	skin.text(self, tip, Rect2(183, 421, 218, 25), 14, Paint.CREAM, true)
