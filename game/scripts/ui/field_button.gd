extends BaseButton
## Pixel button shared by the tool rack, journal and modal pages. BaseButton owns mouse capture;
## keyboard navigation is routed by Main so Enter never triggers both a button and a tile.

const Paint := preload("res://game/scripts/ui/farm_paint.gd")

var skin: Paint
var caption := ""
var detail := ""
var symbol := ""
var style := "paper"
var shortcut_label := ""
var chosen := false
var key_cursor := false


func setup(host: Control, paint: Paint, key: String, bounds: Rect2, label: String,
		look: String = "paper", image: String = "") -> void:
	name = key
	skin = paint
	caption = label
	style = look
	symbol = image
	position = bounds.position
	size = bounds.size
	focus_mode = Control.FOCUS_NONE
	mouse_filter = Control.MOUSE_FILTER_STOP
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	action_mode = BaseButton.ACTION_MODE_BUTTON_RELEASE
	host.add_child(self)
	mouse_entered.connect(queue_redraw)
	mouse_exited.connect(queue_redraw)
	button_down.connect(queue_redraw)
	button_up.connect(queue_redraw)


func _draw() -> void:
	var pushed := is_pressed() and not disabled
	var hover := is_hovered() and not disabled
	var r := Rect2(0, 2 if pushed else (-1 if hover else 0), size.x, size.y)
	var fill := Color("f9dfa9")
	var border := Color("965d36")
	var ink := Paint.INK
	var muted := Color("825332")
	if style == "primary":
		fill = Color("487a49")
		border = Color("284830")
		ink = Paint.CREAM
	elif style == "sunset":
		fill = Color("c86432")
		border = Color("803a24")
		ink = Paint.CREAM
	elif style == "tool":
		fill = Color("ebbb79")
		border = Paint.EDGE
	elif style == "row":
		fill = Color("ffedc4")
		border = Color("c38b51")
	if chosen:
		fill = Color("ffd45c")
		border = Color("854420")
	if hover or key_cursor:
		fill = fill.lightened(0.12)
	if disabled:
		fill = Color("ddc9a6")
		ink = Color("806b54")
		border = Color("ae8f65")
		muted = ink
	if key_cursor and not disabled:
		skin.cut(self, r.grow(3), Paint.GREEN, 6)
	if chosen and style == "tool":
		skin.cut(self, r.grow(3), Color("fff6a1"), 6)
	skin.bevel(self, r, fill, border, 1 if pushed else 3)
	var y := r.position.y
	if style == "row":
		skin.icon(self, symbol, Rect2(13, y + 8, 40, 40))
		skin.text(self, caption, Rect2(64, y + 4, size.x - 96, 24), 17, ink, true, HORIZONTAL_ALIGNMENT_LEFT)
		skin.text(self, detail, Rect2(64, y + 27, size.x - 87, 23), 14, muted, false, HORIZONTAL_ALIGNMENT_LEFT)
		for j in range(5):
			draw_rect(Rect2(size.x - 22 + mini(j, 4 - j) * 3, y + 19 + j * 3, 4, 4), border)
	elif style == "tool":
		skin.icon(self, symbol, Rect2(6, y + 6, 40, 40))
		skin.text(self, caption, Rect2(43, y, 47, size.y), 18, ink, true)
		skin.cut(self, Rect2(size.x - 27, y + 8, 20, 22), Color("85502e"))
		skin.text(self, shortcut_label, Rect2(size.x - 27, y + 8, 20, 22), 14, Paint.CREAM, true)
		if chosen:
			var middle := size.x * 0.5
			for i in range(4):
				draw_rect(Rect2(middle - 8 + i * 2, y - 11 + i * 2, 16 - i * 4, 2), Color("fff5a7"))
	else:
		var font_px := 19 if style in ["primary", "sunset"] else 16
		if not symbol.is_empty():
			skin.icon(self, symbol, Rect2(size.x * 0.5 - 71, y + (size.y - 32) * 0.5, 32, 32))
			skin.text(self, caption, Rect2(38, y, size.x - 38, size.y), font_px, ink, true)
		else:
			skin.text(self, caption, r.grow(-4), font_px, ink, true)
