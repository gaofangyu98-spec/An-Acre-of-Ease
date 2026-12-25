extends Control
## A single active page owns keyboard navigation. Hidden pages cannot retain GUI focus.

signal chosen_action(key: String)

const Paint := preload("res://game/scripts/ui/farm_paint.gd")
const FieldButton := preload("res://game/scripts/ui/field_button.gd")
var skin: Paint
var buttons: Dictionary = {}
var _cursor := ""
var _locked := false
var _inactive: Array = []


func add_button(key: String, r: Rect2, label: String, style: String = "paper", icon: String = "") -> FieldButton:
	var item := FieldButton.new()
	item.setup(self, skin, key, r, label, style, icon)
	item.pressed.connect(_select.bind(key))
	buttons[key] = item
	return item


func _select(key: String) -> void:
	if not _locked and is_visible_in_tree() and buttons[key].visible and not buttons[key].disabled:
		chosen_action.emit(key)


func lock_buttons(value: bool) -> void:
	_locked = value
	for key: String in buttons:
		var button: FieldButton = buttons[key]
		button.disabled = value or key in _inactive
		button.mouse_default_cursor_shape = CURSOR_ARROW if button.disabled else CURSOR_POINTING_HAND
		button.queue_redraw()


func set_cursor(key: String) -> void:
	if _cursor == key:
		return
	_cursor = key
	for id: String in buttons:
		buttons[id].key_cursor = id == key
		buttons[id].queue_redraw()


func cycle(step: int) -> void:
	var active: Array[String] = []
	for key: String in buttons:
		if buttons[key].visible and not buttons[key].disabled:
			active.append(key)
	if active.is_empty():
		return
	var index := active.find(_cursor)
	if index < 0:
		index = -1 if step > 0 else 0
	set_cursor(active[posmod(index + step, active.size())])


func has_cursor() -> bool:
	return not _cursor.is_empty()


func confirm() -> void:
	if has_cursor():
		_select(_cursor)
