extends "res://game/scripts/ui/button_page.gd"
## Modal pages reuse the same controls. A full-size STOP layer shields the farm even when
## there is no visible button under the pointer. No persistent data lives in this page.

const Farm := preload("res://game/scripts/gameplay/farm_view.gd")
const TITLES := {
	"shop": "村口小铺", "order": "邻里订单", "expansion": "扩建农田", "day": "结束今天？",
	"pause": "歇一会儿", "temporary_available": "发现临时存档", "recovered_backup": "已从备份恢复",
	"recovered_temporary": "已恢复临时存档", "commit_uncertain": "进度尚未确认",
	"saved_degraded": "进度已入账", "write_blocked": "存档已保护", "save_error": "无法保存",
	"startup_error": "暂时不能进入农场", "opening": "回到田里",
}
const SYMBOLS := {"shop": "shop", "order": "order", "expansion": "expansion", "day": "day", "pause": "radish"}
const LOCKED_PAGES := ["commit_uncertain", "saved_degraded", "write_blocked", "startup_error"]

var page := ""
var buying := true
var quantity := 1
var _snapshot: Dictionary = {}
var _rules: Dictionary = {}
var _farm: Farm
var _lines: Array = []
var _note := ""
var _working := ""


func setup(paint: Paint, farm: Farm) -> void:
	skin = paint
	_farm = farm
	mouse_filter = MOUSE_FILTER_STOP
	add_button("buy", Rect2(289, 164, 186, 38), "买种子")
	add_button("sell", Rect2(485, 164, 186, 38), "卖白萝卜")
	add_button("minus", Rect2(372, 257, 44, 38), "−")
	add_button("plus", Rect2(504, 257, 44, 38), "+")
	add_button("max", Rect2(563, 257, 91, 38), "最多")
	add_button("back", Rect2(293, 373, 151, 46), "返回")
	add_button("confirm", Rect2(461, 373, 206, 46), "确定", "primary")
	hide()


func open_page(key: String, state: Dictionary, rules: Dictionary, lines: Array = []) -> void:
	page = key
	_snapshot = state
	_rules = rules
	_lines = lines
	_note = ""
	_working = ""
	buying = true
	quantity = 1
	visible = not page.is_empty()
	if not visible:
		set_cursor("")
		return
	_inactive.clear()
	for id: String in buttons:
		buttons[id].visible = id in ["back", "confirm"] or page == "shop"
	var primary: FieldButton = buttons.confirm
	var secondary: FieldButton = buttons.back
	primary.caption = "确定"
	primary.style = "primary"
	secondary.caption = "返回"
	primary.position.x = 461
	if page in LOCKED_PAGES or page in ["recovered_backup", "recovered_temporary"]:
		secondary.hide()
		primary.position.x = 377
		primary.caption = "退出游戏" if page in LOCKED_PAGES else "回到农田"
	match page:
		"opening":
			primary.hide()
			secondary.hide()
		"shop":
			_update_trade()
		"order":
			var order: Dictionary = rules.order
			var inventory: int = state.economy.items[order.item_id]
			var done: bool = order.order_id in state.orders.history
			_lines = [
				"“想炖一锅萝卜汤，能给我送些白萝卜吗？”",
				"交付 %d 份白萝卜，获得 %d 金币。" % [order.quantity, order.reward_gold],
				"已送到邻居家。谢谢你！" if done else "菜篮里有 %d 份，交付后还可出售余量。" % inventory,
			]
			primary.caption = "已交付" if done else "交付订单"
			if done or inventory < order.quantity:
				_inactive.append("confirm")
		"expansion":
			var offer: Dictionary = rules.expansion
			var done: bool = offer.expansion_id in state.farm.expansion.purchased_ids
			var full: bool = state.economy.items[offer.item_id] + offer.quantity > rules.max_stack
			_lines = [
				"把篱笆往后挪一挪，再开 %d 格新田。" % offer.unlocks.size(),
				"花费 %d 金币，还赠送 %d 粒种子。" % [offer.cost, offer.quantity],
				"新地记得先锄地，再播种。" if done else "现在有 %d 金币。" % state.economy.gold,
			]
			if full and not done:
				_lines[2] = "种子袋太满，请先播种，留出赠种空间。"
			primary.caption = "已扩建" if done else "确认扩建"
			if done or state.economy.gold < offer.cost or full:
				_inactive.append("confirm")
		"day":
			_lines = ["今天浇了 %d 格，明早就能看到变化。" % _farm.wet,
				"还有 %d 格没浇水，今天不会长大。" % _farm.dry if _farm.dry else "漏浇不会枯萎，成熟的萝卜也会保留。",
				"第 %d 天    →    第 %d 天" % [state.time.day, state.time.day + 1]]
			primary.caption = "睡到明天"
			primary.style = "sunset"
		"pause":
			_lines = ["1 锄地　2 播种　3 浇水　4 收获", "鼠标点田块，或方向键选格、回车操作。",
				"Tab 选按钮，Esc 返回。暂停时不会过日。"]
			primary.caption = "继续种田"
			secondary.caption = "保存并退出"
		"temporary_available":
			primary.caption = "确认恢复临时档"
			secondary.caption = "退出，不恢复"
		"save_error":
			primary.caption = "返回农田"
			secondary.caption = "退出，不再写入"
	lock_buttons(false)
	set_cursor("")
	if primary.visible and not primary.disabled:
		set_cursor("confirm")
	elif secondary.visible:
		set_cursor("back")
	queue_redraw()


func trade_controls(key: String) -> void:
	match key:
		"buy", "sell":
			buying = key == "buy"
			quantity = 1
		"minus": quantity -= 1
		"plus": quantity += 1
		"max": quantity = _max_trade()
	quantity = clampi(quantity, 1, maxi(1, _max_trade()))
	_note = ""
	_update_trade()
	lock_buttons(false)
	if buttons[_cursor].disabled:
		set_cursor("confirm" if not buttons.confirm.disabled else "back")
	queue_redraw()


func _max_trade() -> int:
	var economy: Dictionary = _snapshot.economy
	if buying:
		var spare: int = _rules.max_stack - economy.items[_rules.seed.item_id]
		return mini(spare, floori(float(economy.gold) / _rules.seed.seed_price))
	var room: int = _rules.max_gold - economy.gold
	return mini(economy.items[_rules.crop.crop_id], floori(float(room) / _rules.crop.sell_price))


func _update_trade() -> void:
	var amount := _max_trade()
	_inactive.clear()
	buttons.buy.chosen = buying
	buttons.sell.chosen = not buying
	buttons.confirm.caption = "确认购买" if buying else "确认出售"
	if quantity <= 1:
		_inactive.append("minus")
	if quantity >= amount:
		_inactive.append_array(["plus", "max"])
	if amount < 1:
		_inactive.append("confirm")


func working(line: String) -> void:
	_working = line
	lock_buttons(not line.is_empty())
	queue_redraw()


func error_note(line: String) -> void:
	_note = line
	queue_redraw()


func _draw() -> void:
	if page.is_empty():
		return
	draw_rect(Rect2(0, 0, 960, 540), Color("251f22a0"))
	skin.paper(self, Rect2(250, 83, 460, 366))
	var symbol: String = SYMBOLS.get(page, "order")
	skin.icon(self, symbol, Rect2(292, 100, 44, 44))
	skin.text(self, TITLES.get(page, "农场手账"), Rect2(338, 98, 285, 48), 24, Paint.GREEN, true)
	skin.star(self, Vector2(646, 122), Color("c7843c"), 4)
	skin.star(self, Vector2(659, 114), Color("dfa145"), 2)
	skin.seam(self, 287, 149, 384)
	if page == "shop":
		_draw_trade()
	else:
		for i in range(_lines.size()):
			var accent := i == 1
			skin.text(self, _lines[i], Rect2(281, 174 + i * 49, 398, 41), 18 if accent else 17,
				Paint.GREEN if accent else Paint.INK, accent)
	var note := _working if not _working.is_empty() else _note
	if not note.is_empty():
		skin.text(self, note, Rect2(288, 331, 384, 30), 15, Paint.RED if _working.is_empty() else Paint.GREEN, true)
	skin.seam(self, 287, 361, 384)


func _draw_trade() -> void:
	var economy: Dictionary = _snapshot.economy
	var stock: int = economy.items[_rules.seed.item_id] if buying else economy.items[_rules.crop.crop_id]
	var price: int = _rules.seed.seed_price if buying else _rules.crop.sell_price
	var summary := "%d 金 / 粒   ·   已有 %d 粒" if buying else "%d 金 / 份   ·   库存 %d 份"
	skin.icon(self, "seed" if buying else "radish", Rect2(305, 212, 36, 36))
	skin.text(self, summary % [price, stock], Rect2(344, 211, 198, 36), 16, Paint.INK, true)
	skin.text(self, "余 %d 金" % economy.gold, Rect2(544, 211, 120, 36), 16, Paint.FADED)
	skin.text(self, "数量", Rect2(305, 257, 62, 38), 17, Paint.INK)
	skin.text(self, str(quantity), Rect2(421, 257, 79, 38), 23, Paint.GREEN, true)
	var label := ("共需 %d 金币" if buying else "可得 %d 金币") % (price * quantity)
	var info := "小铺的种子可以直接播在翻好的地里。" if buying else "出售后，这些白萝卜就不能交订单了。"
	if _max_trade() < 1:
		if buying:
			label = "种子袋已满" if stock == _rules.max_stack else "金币还不够，先卖些白萝卜吧"
		else:
			label = "还没有收成" if stock == 0 else "钱袋已满"
	skin.text(self, label, Rect2(282, 303, 396, 28), 17, Paint.GREEN, true)
	if _note.is_empty() and _working.is_empty():
		skin.text(self, info, Rect2(289, 333, 383, 23), 14, Paint.FADED)
