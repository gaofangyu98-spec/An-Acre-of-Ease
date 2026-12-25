extends SceneTree
## TASK-003-QA-PREP / v0.1.0 / context_revision 3.
## Contract and input probe for TASK-004. Run only from a whitelisted isolated copy:
##   Godot_v4.8-stable_win64_console.exe --headless --path <isolated-project>
##     --script res://tests/qa/run_client_contract.gd
## The injected StateService uses MemoryFiles and never opens player user:// saves.

const MainScene := preload("res://game/scenes/Main.tscn")
const Service := preload("res://game/scripts/state/state_service.gd")
const Store := preload("res://game/scripts/state/save_store.gd")
const Memory := preload("res://tests/fixtures/state/memory_files.gd")

const MAIN_SCENE := "res://game/scenes/Main.tscn"
const REQUIRED_METHODS := ["set_state_service", "is_busy", "current_snapshot", "current_panel"]
const REQUIRED_SIGNALS := ["operation_finished"]
const FARM_CELL := Vector2(172, 128) # Main.tscn Farm position + first scaled tile center.
const SHOP_BUTTON := Vector2(773, 210)

var _checks := 0
var _failures := 0
var _operation_done := false
var _last_operation := ""
var _last_result: Dictionary = {}
var _main: Node2D


func _initialize() -> void:
	if not ResourceLoader.exists(MAIN_SCENE):
		print("TASK-003-QA-PREP client_contract=blocked reason=Main.tscn_missing checks=0 failures=0")
		quit(2)
		return
	await _probe()
	_finish()


func _probe() -> void:
	var packed := ResourceLoader.load(MAIN_SCENE) as PackedScene
	_check(packed != null, "Main.tscn loads as PackedScene")
	if packed == null:
		return
	var main := packed.instantiate() as Node2D
	_main = main
	_check(main != null, "Main scene instantiates")
	if main == null:
		return
	for method in REQUIRED_METHODS:
		_check(main.has_method(method), "Main exposes " + method)
	for signal_name in REQUIRED_SIGNALS:
		_check(main.has_signal(signal_name), "Main exposes " + signal_name + " signal")
	if not main.has_method("set_state_service") or not main.has_signal("operation_finished"):
		main.free()
		return

	var service := Service.new(Store.new(Memory.new()))
	_check(not main.is_inside_tree(), "service injected before scene tree")
	_check(main.set_state_service(service), "set_state_service accepts isolated service before tree")
	main.operation_finished.connect(_operation_finished)
	_operation_done = false
	_last_operation = ""
	_last_result = {}
	get_root().add_child(main)
	_check(await _wait_for_operation(), "startup operation completed")
	_check(main.current_snapshot() is Dictionary and not main.current_snapshot().is_empty(), "current_snapshot is ready")
	_check(main.current_panel() is String, "current_panel returns String")
	_check(not main.is_busy(), "startup leaves worker idle")
	var start_snapshot: Dictionary = main.current_snapshot()
	_check(start_snapshot.economy.gold == 0 and start_snapshot.economy.items.seed_radish == 6,
		"startup snapshot has 0 gold and 6 seeds")

	_send_key(KEY_1)
	await process_frame
	_operation_done = false
	_send_mouse_click(FARM_CELL)
	_send_mouse_click(FARM_CELL) # second click occurs while first request is busy
	_check(await _wait_for_operation(), "till operation completed")
	var tilled_snapshot: Dictionary = main.current_snapshot()
	_check(_last_operation == "till_tile" and _last_result.get("accepted", false), "first click tills tile")
	_check(tilled_snapshot.state_revision == start_snapshot.state_revision + 1, "rapid second click does not duplicate revision")
	_check(tilled_snapshot.farm.tiles[0].soil_state == "tilled", "rapid second click leaves one till result")

	# Headless has no OS mouse queue; call the production journal route with a real
	# InputEvent-probed farm operation above, then use the same emitted action key
	# for the modal contract. Graphical Control hit-testing remains a TASK-006 black-box case.
	main._journal("shop")
	await process_frame
	_check(main.current_panel() == "shop", "shop action opens modal panel")
	var modal_snapshot: Dictionary = main.current_snapshot()
	_send_mouse_click(FARM_CELL)
	await process_frame
	_check(main.current_snapshot() == modal_snapshot, "modal layer blocks farm click penetration")
	_send_key(KEY_ESCAPE)
	await process_frame
	_check(main.current_panel().is_empty(), "escape closes shop modal")

	main.queue_free()
	await process_frame


func _send_key(keycode: Key) -> void:
	var event := InputEventKey.new()
	event.keycode = keycode
	event.physical_keycode = keycode
	event.pressed = true
	_main._input(event)


func _send_mouse_click(position: Vector2) -> void:
	var press := InputEventMouseButton.new()
	press.button_index = MOUSE_BUTTON_LEFT
	press.position = position
	press.global_position = position
	press.pressed = true
	_main._unhandled_input(press)
	var release := InputEventMouseButton.new()
	release.button_index = MOUSE_BUTTON_LEFT
	release.position = position
	release.global_position = position
	release.pressed = false
	_main._unhandled_input(release)


func _wait_for_operation() -> bool:
	var frames := 0
	while not _operation_done and frames < 600:
		await process_frame
		frames += 1
	return _operation_done


func _operation_finished(operation: String, result: Dictionary) -> void:
	_last_operation = operation
	_last_result = result.duplicate(true)
	_operation_done = true


func _check(ok: bool, label: String) -> void:
	_checks += 1
	if not ok:
		_failures += 1
		push_error("TASK-003-QA-PREP client_contract: " + label)


func _finish() -> void:
	print("TASK-003-QA-PREP client_contract checks=%d failures=%d" % [_checks, _failures])
	quit(0 if _failures == 0 else 1)
