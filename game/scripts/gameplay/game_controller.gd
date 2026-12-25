extends Node2D
## Only this node dispatches state changes. Farm, HUD and dialog render disposable snapshots.

signal operation_finished(operation: String, result: Dictionary)

const Service := preload("res://game/scripts/state/state_service.gd")
const Worker := preload("res://game/scripts/gameplay/state_worker.gd")
const Farm := preload("res://game/scripts/gameplay/farm_view.gd")
const Paint := preload("res://game/scripts/ui/farm_paint.gd")
const Ledger := preload("res://game/scripts/ui/farm_hud.gd")
const Dialog := preload("res://game/scripts/ui/ledger_dialog.gd")
const FIELD_ACTIONS := ["till_tile", "plant_radish", "water_tile", "harvest_crop"]
const MOVES := {"move_left": Vector2i.LEFT, "move_right": Vector2i.RIGHT,
	"move_up": Vector2i.UP, "move_down": Vector2i.DOWN}
const ERRORS := {
	"TILE_LOCKED": "这块地还没开放，去看看扩建吧。", "TILE_NOT_TILLED": "先用锄头把地翻松。",
	"CROP_EXISTS": "这块地已经种上萝卜了。", "INVALID_CROP": "这里还没有萝卜，先播种吧。",
	"INSUFFICIENT_SEEDS": "种子用完了，去村口小铺买一些吧。", "ALREADY_WATERED": "今天已经浇过水了。",
	"CROP_ALREADY_MATURE": "已经成熟，用收获工具拔萝卜吧。", "CROP_NOT_MATURE": "萝卜还在长，浇水后记得过日。",
	"INSUFFICIENT_GOLD": "金币还不够。", "INSUFFICIENT_INVENTORY": "菜篮里没有这么多萝卜。",
	"INVENTORY_FULL": "装不下了，先腾点位置。", "RESOURCE_OVERFLOW": "已到存放上限。",
	"ORDER_REQUIREMENTS_NOT_MET": "还没攒够白萝卜。", "ORDER_ALREADY_SETTLED": "已经给邻居送过萝卜了。",
	"EXPANSION_ALREADY_PURCHASED": "农田已经全部开放。", "INVALID_QUANTITY": "请重新选择数量。",
	"STALE_REVISION": "进度已刷新，请核对后重新操作。", "DUPLICATE_ACTION": "这次操作已经处理过了。",
	"INVALID_TILE": "请点选田块。", "INVALID_ACTION": "当前不能这样操作。",
	"INVALID_ORDER": "没有这份订单。", "INVALID_ITEM": "小铺没有这种商品。", "INVALID_EXPANSION": "这片地不能扩建。",
}

@onready var farm: Farm = $Farm
@onready var hud: Ledger = $Interface/HUD
@onready var dialog: Dialog = $Interface/ModalLayer

var _skin: Paint
var _service: Service
var _worker := Worker.new()
var _snapshot := {}
var _rules := {}
var _operation := ""
var _temporary_checksum := ""
var _pending_exit := false
var _write_blocked := false
var _tool := 0
var _old_auto_quit := true
var _last_click := ""
var _last_click_time := -1000
var _busy_age := 0.0


# Dependency injection is restricted to construction. No test fixture, file path, argument or
# debug switch is referenced in a production scene. Tests inject the same Service with a memory store.
func set_state_service(service: Service) -> bool:
	if is_inside_tree() or service == null or _service != null:
		return false
	_service = service
	return true


func is_busy() -> bool:
	return not _operation.is_empty()


func current_snapshot() -> Dictionary:
	return _snapshot.duplicate(true)


func current_panel() -> String:
	return dialog.page if is_node_ready() else ""


func _ready() -> void:
	_old_auto_quit = get_tree().auto_accept_quit
	get_tree().auto_accept_quit = false
	_skin = Paint.new()
	farm.skin = _skin
	hud.setup(_skin, farm)
	dialog.setup(_skin, farm)
	hud.chosen_action.connect(_journal)
	dialog.chosen_action.connect(_modal)
	hud.hide()
	_panel("opening", ["正在翻开农场手账…"])
	if _worker.open(_service) == OK:
		_service = null
		_dispatch("start")
	else:
		_guard("startup_error", ["未能启动存档服务。", "请关闭游戏后重新打开。"])
	queue_redraw()


func _draw() -> void:
	if _skin == null:
		return
	if not _skin.sprite(self, "scene", Rect2(0, 0, 960, 540)):
		draw_rect(Rect2(0, 0, 960, 540), Color("96bb6a"))
		draw_rect(Rect2(0, 0, 960, 73), Color("f4dc9a"))
		draw_rect(Rect2(0, 435, 960, 105), Color("82a956"))


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST and is_node_ready():
		_close_requested()


func _exit_tree() -> void:
	_worker.close()
	get_tree().auto_accept_quit = _old_auto_quit


func _close_requested() -> void:
	if is_busy():
		_pending_exit = true
		return
	if _write_blocked or _snapshot.is_empty() or dialog.page in ["temporary_available", "save_error"]:
		# No checkpoint after a protection/error notice, even for Alt+F4.
		get_tree().quit()
		return
	_pending_exit = true
	_dispatch("save_game")


func _process(delta: float) -> void:
	if not is_busy():
		return
	_busy_age += delta
	var reply := _worker.poll()
	if not reply.is_empty():
		var op := _operation
		_operation = ""
		_busy_age = 0.0
		hud.pending("")
		dialog.working("")
		_receive(op, reply)
		_refresh_locks()
		if _pending_exit and op != "save_game" and not _write_blocked and not _snapshot.is_empty():
			_close_requested()
		operation_finished.emit(op, reply.duplicate(true))
	elif _busy_age >= 0.10:
		var dots := ".".repeat(1 + int(_busy_age * 4.0) % 3)
		var progress := "正在保存" + dots
		if _operation == "start":
			progress = "正在打开农场" + dots
		elif _pending_exit:
			progress = "正在核对进度，随后退出" + dots
		if dialog.visible:
			dialog.working(progress)
		else:
			hud.pending(progress)


func _refresh_locks() -> void:
	hud.lock_buttons(is_busy() or _write_blocked or dialog.visible or _snapshot.is_empty())
	dialog.lock_buttons(is_busy())


func _panel(key: String = "", lines: Array = []) -> void:
	farm.point_to(Vector2i(-1, -1))
	hud.set_cursor("")
	dialog.open_page(key, _snapshot, _rules, lines)
	_refresh_locks()


func _guard(key: String, lines: Array) -> void:
	_pending_exit = false
	_write_blocked = true
	_panel(key, lines)


func _dispatch(op: String, args: Dictionary = {}) -> void:
	if is_busy() or _write_blocked:
		return
	if not _worker.send(op, args):
		_guard("startup_error", ["存档服务暂时不可用。", "为保护进度，已停止写入。"])
		return
	_operation = op
	_refresh_locks()


func _submit(kind: String, data: Dictionary) -> void:
	if _snapshot.is_empty() or _write_blocked or is_busy() or _pending_exit:
		return
	# Repeated mouse presses can outlive the service's busy period on a fast machine.
	# Debounce identical targets only; switching tiles never incurs a global cooldown.
	var key := kind + ":" + str(data.get("tile_id", ""))
	var now := Time.get_ticks_msec()
	if key == _last_click and now - _last_click_time < 220:
		return
	_last_click = key
	_last_click_time = now
	_dispatch(kind, {"protocol_version": _rules.protocol_version,
		"expected_revision": _snapshot.state_revision, "payload": data})


func _receive(op: String, result: Dictionary) -> void:
	var status: String = result.get("status", "")
	var error: Variant = result.get("error_code")
	var accepted: bool = result.get("accepted", false)
	if op == "start":
		_rules = result.get("rules", {})
	var snap: Dictionary = result.get("snapshot", {})
	if accepted or error == "STALE_REVISION":
		if snap.is_empty() or _rules.is_empty() or snap.get("state_revision") != result.get("state_revision"):
			_guard("commit_uncertain", ["未能核对进度。", "请退出并重新打开，切勿重复操作。"])
			return
		_snapshot = snap
		farm.set_farm(_snapshot, _rules)
		hud.update_book(_snapshot, _rules, _tool)
		hud.show()
	if status == "saved_degraded":
		_guard(status, ["本次变更已经保存，不要再次提交。", "存档校验有警告，已暂停写入。", "请退出并重新打开，核对进度。"])
		return
	if status == "commit_uncertain":
		_guard(status, ["目前无法确认最后一次操作是否已保存。", "已停止写入，请勿重复操作。", "请退出并重新打开，核对实际进度。"])
		return
	if result.get("write_blocked", false) or error == "SAVE_INCOMPATIBLE":
		var reason := "检测到更高版本的存档。" if error == "SAVE_INCOMPATIBLE" else "有存档无法安全写入。"
		if status == "recovered_backup":
			reason = "已从备份恢复，但有文件无法写入。"
		_guard("write_blocked", [reason, "为保护原文件，本次不会写入。", "请检查存档版本和文件权限。"])
		return
	if status == "temporary_available" and not str(result.get("temporary_checksum", "")).is_empty():
		_temporary_checksum = result.temporary_checksum
		_pending_exit = false
		_panel(status, ["主档和备份都不可用。", "有一份通过校验的临时存档。", "是否用这份临时档恢复进度？"])
		return
	if not accepted:
		_failure(op, error, status)
		return
	if op == "save_game":
		get_tree().quit()
		return
	if status in ["recovered_backup", "recovered_temporary"]:
		_panel(status, ["已重新读入第 %d 天的记录。" % _snapshot.time.day, "请核对手账，再继续种田。"])
		return
	_panel()
	if op in FIELD_ACTIONS:
		farm.feedback(FIELD_ACTIONS.find(op))
	var notes := {"till_tile": "地翻好啦，可以播种了。", "plant_radish": "种好了，记得浇水。",
		"water_tile": "浇好水了，过日后会长大。", "harvest_crop": "白萝卜已放进菜篮。",
		"buy_seed": "种子已装进种子袋。", "sell_produce": "白萝卜已售出，金币已入账。",
		"fulfill_order": "订单已送达，谢礼到账！", "purchase_expansion": "新田已开，赠种已收到！",
		"advance_day": "早啊，来看看田里有什么变化。"}
	hud.message(notes.get(op, ""))


func _failure(op: String, error: Variant, status: String) -> void:
	if op in ["start", "confirm_temporary_recovery"] or error in ["SAVE_CORRUPT", "INVALID_STATE"]:
		var reason := "未能读到有效进度，不会自动另建存档。"
		if error == "SAVE_WRITE_FAILED":
			reason = "未能打开存档，请检查目录和写入权限。"
		_guard("startup_error", [reason, "为保护已有文件，本次停止操作。"])
	elif status in ["disk_changed", "protected_slot", "primary_changed", "target_changed"]:
		_guard("write_blocked", ["存档内容或文件权限发生变化。", "请退出并重新打开，核对进度。"])
	elif error == "SAVE_WRITE_FAILED" or op == "save_game":
		_pending_exit = false
		var line := "未能确认退出前的存档。" if op == "save_game" else "这次操作没有保存，进度未变。"
		_panel("save_error", [line, "请检查写入权限、可用空间和系统策略。", "选择退出不会再次写入。"])
	else:
		var tip: String = ERRORS.get(error, "操作没有完成，请检查当前状态。")
		if error == "INVALID_ACTION" and op == "till_tile":
			tip = "这块地已经翻好了。"
		if error == "STALE_REVISION":
			_panel()
		if dialog.visible:
			dialog.error_note(tip)
		else:
			hud.message(tip, true)


func _journal(key: String) -> void:
	if dialog.visible or is_busy() or _write_blocked:
		return
	if key in Ledger.TOOL_ACTIONS:
		_tool = Ledger.TOOL_ACTIONS.find(key)
		hud.set_cursor("")
		hud.message()
		hud.update_book(_snapshot, _rules, _tool)
	elif key in ["shop", "order", "expansion", "day", "pause"]:
		_panel(key)


func _modal(key: String) -> void:
	if is_busy() or not dialog.visible:
		return
	var page := dialog.page
	if page in Dialog.LOCKED_PAGES:
		if key == "confirm":
			get_tree().quit()
		return
	if key == "back":
		if page == "pause":
			_close_requested()
		elif page in ["temporary_available", "save_error"]:
			get_tree().quit()
		else:
			_panel()
		return
	if key != "confirm":
		if page == "shop":
			dialog.trade_controls(key)
		return
	match page:
		"shop":
			var item: String = _rules.seed.item_id if dialog.buying else _rules.crop.crop_id
			_submit("buy_seed" if dialog.buying else "sell_produce", {"item_id": item, "quantity": dialog.quantity})
		"order": _submit("fulfill_order", {"order_id": _rules.order.order_id})
		"expansion": _submit("purchase_expansion", {"expansion_id": _rules.expansion.expansion_id})
		"day": _submit("advance_day", {"amount": 1})
		"temporary_available":
			_dispatch("confirm_temporary_recovery", {"temporary_checksum": _temporary_checksum})
			_temporary_checksum = ""
		_: _panel()


func _input(event: InputEvent) -> void:
	if not is_node_ready():
		return
	if is_busy():
		if event is InputEventMouseButton or event is InputEventKey:
			get_viewport().set_input_as_handled()
		return
	if event is InputEventMouseMotion and not dialog.visible:
		farm.point_to(farm.cell_at(event.position))
	if not event is InputEventKey or not event.pressed or event.alt_pressed or event.ctrl_pressed:
		return
	if event.echo:
		get_viewport().set_input_as_handled()
		return
	if event.is_action_pressed("cancel_action"):
		if dialog.page in Dialog.LOCKED_PAGES or dialog.page == "temporary_available":
			# Never recover, dismiss an error or exit merely because Escape was held.
			pass
		elif dialog.visible:
			_panel()
		elif hud.has_cursor():
			hud.set_cursor("")
		else:
			_panel("pause")
	elif event.keycode == KEY_TAB:
		var page: Control = dialog if dialog.visible else hud
		page.cycle(-1 if event.shift_pressed else 1)
	elif dialog.visible:
		if event.is_action_pressed("confirm_action"):
			dialog.confirm()
		elif event.is_action_pressed("move_left") or event.is_action_pressed("move_up"):
			dialog.cycle(-1)
		elif event.is_action_pressed("move_right") or event.is_action_pressed("move_down"):
			dialog.cycle(1)
	else:
		_world_key(event)
	get_viewport().set_input_as_handled()


func _world_key(event: InputEventKey) -> void:
	if _snapshot.is_empty() or _write_blocked:
		return
	if event.is_action_pressed("confirm_action"):
		if hud.has_cursor():
			hud.confirm()
		else:
			_use_tool()
		return
	for action: String in Ledger.TOOL_ACTIONS:
		if event.is_action_pressed(action):
			_journal(action)
			return
	for direction: String in MOVES:
		if event.is_action_pressed(direction):
			hud.set_cursor("")
			farm.point_to(Vector2i(-1, -1))
			farm.select_cell(farm.selected + MOVES[direction])
			hud.queue_redraw()
			return


func _unhandled_input(event: InputEvent) -> void:
	if not event is InputEventMouseButton or not event.is_action_pressed("farm_primary"):
		return
	if is_busy() or dialog.visible or _snapshot.is_empty() or _write_blocked:
		return
	var cell := farm.cell_at(event.position)
	if cell.x >= 0:
		get_viewport().set_input_as_handled()
		hud.set_cursor("")
		farm.select_cell(cell)
		hud.queue_redraw()
		_use_tool()


func _use_tool() -> void:
	_submit(FIELD_ACTIONS[_tool], {"tile_id": farm.tile_key(farm.selected)})
