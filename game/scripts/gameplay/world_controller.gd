extends "res://game/scripts/gameplay/game_controller.gd"
## Replace the fixed-grid input and backdrop, not the transaction/close/recovery paths.
## Walking, turning and picking never enqueue work on StateWorker.

const Grid := preload("res://game/scripts/gameplay/world_grid.gd")
const Farmer := preload("res://game/scripts/gameplay/world_player.gd")
const WorldHUD := preload("res://game/scripts/ui/world_hud.gd")
const TOO_FAR := "附近没有土地，走近后按 E/空格交互。"
const LOCKED := "这块地还没开放，去扩建农田。"

@onready var player: Farmer = $Player
@onready var overlay: WorldHUD = $Interface/HUD
var _held_interact := {}
var _wait_for_neutral := false


func _draw() -> void:
	# Map owns the world background. Never draw the original screen-sized farm here.
	pass


func current_panel() -> String:
	if is_node_ready() and overlay.book_open:
		return "ledger"
	return super.current_panel()


func current_target() -> String:
	if not is_node_ready() or farm.selected == Grid.NONE:
		return ""
	return farm.tile_key(farm.selected)


func _can_walk() -> bool:
	return not (is_busy() or _pending_exit or _write_blocked or _snapshot.is_empty()
		or dialog.visible or overlay.book_open)


func _refresh_locks() -> void:
	super._refresh_locks()
	if not _can_walk():
		player.stop()
		_wait_for_neutral = _moving_key_held()


func _moving_key_held() -> bool:
	for action: String in MOVES:
		if Input.is_action_pressed(action):
			return true
	return false


func _physics_process(delta: float) -> void:
	if not _can_walk():
		_wait_for_neutral = _moving_key_held()
		return
	# Movement keys used to navigate a modal must be released before walking again.
	if _wait_for_neutral:
		_wait_for_neutral = _moving_key_held()
		if _wait_for_neutral:
			return
	player.step(Input.get_vector("move_left", "move_right", "move_up", "move_down"), delta)
	_sync_target()
	overlay.avoid_player(player.get_global_transform_with_canvas().origin.y)


func _sync_target() -> void:
	var cell := Grid.nearest(player.global_position, player.facing)
	if cell != farm.selected:
		farm.select_cell(cell)
		hud.message()


func _journal(key: String) -> void:
	if is_busy() or _write_blocked or dialog.visible or _snapshot.is_empty() or _pending_exit:
		return
	if key == "ledger":
		overlay.set_book(not overlay.book_open)
		_refresh_locks()
		return
	if overlay.book_open:
		if key not in WorldHUD.BOOK_KEYS and key != "pause":
			return
		overlay.set_book(false)
	super._journal(key)


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_WINDOW_FOCUS_OUT:
		_held_interact.clear()
		_wait_for_neutral = true


func _input(event: InputEvent) -> void:
	if not is_node_ready():
		return
	if event is InputEventKey and event.is_action("interact_action"):
		# Track releases even during a save, pause or modal. Neither a held key, a
		# keyboard repeat nor a second key in the same chord creates a queued action.
		get_viewport().set_input_as_handled()
		var code: int = event.physical_keycode if event.physical_keycode else event.keycode
		if not event.pressed:
			_held_interact.erase(code)
			return
		var edge: bool = _held_interact.is_empty() and not event.echo
		_held_interact[code] = true
		if edge and not event.alt_pressed and not event.ctrl_pressed and _can_walk():
			_use_tool()
		return
	if is_busy() or dialog.visible:
		super._input(event)
		return
	if not event is InputEventKey or not event.pressed:
		return
	get_viewport().set_input_as_handled()
	if event.echo or event.alt_pressed or event.ctrl_pressed or _write_blocked or _pending_exit:
		return
	# Keep Tab usable in the staged input preset as well as in the final mapping.
	# Backspace is an editing key, not an alternate shortcut for the book.
	if event.keycode == KEY_TAB or (event.keycode != KEY_BACKSPACE and event.is_action_pressed("ledger_toggle")):
		_journal("ledger")
	elif overlay.book_open:
		if event.is_action_pressed("cancel_action"):
			_journal("ledger")
		elif event.is_action_pressed("confirm_action"):
			hud.confirm()
		elif event.is_action_pressed("move_left") or event.is_action_pressed("move_up"):
			hud.cycle(-1)
		elif event.is_action_pressed("move_right") or event.is_action_pressed("move_down"):
			hud.cycle(1)
	elif event.is_action_pressed("cancel_action"):
		_panel("pause")
	else:
		for action: String in Ledger.TOOL_ACTIONS:
			if event.is_action_pressed(action):
				_journal(action)
				return


func _unhandled_input(event: InputEvent) -> void:
	if not event is InputEventMouseButton or not event.is_action_pressed("farm_primary"):
		return
	get_viewport().set_input_as_handled()
	if not _can_walk():
		return
	var cell := farm.cell_at(event.position)
	if cell == Grid.NONE:
		return
	if not Grid.within_reach(player.global_position, cell):
		hud.message("这块地有点远，再往它旁边走几步。", true)
		return
	# Clicking can break facing ties, but never overrides distance or uses a tool.
	player.turn(Grid.plot_center(cell) - player.global_position)
	player.stop()
	_sync_target()
	if cell != farm.selected:
		hud.message("再靠近一点，金色亮框才是要照料的田块。")
	elif not farm.tiles[current_target()].unlocked:
		hud.message(LOCKED, true)
	else:
		hud.message("已选中亮框里的土地，按 E 或空格干活。")


func _use_tool() -> void:
	if not _can_walk():
		return
	_sync_target()
	var id := current_target()
	if id.is_empty():
		hud.message(TOO_FAR, true)
	elif not farm.tiles[id].unlocked:
		hud.message(LOCKED, true)
	else:
		_submit(FIELD_ACTIONS[_tool], {"tile_id": id})
