extends SceneTree
## TASK-003-QA-PREP / v0.1.0 / context_revision 3.
## Capture initial, mature and expansion viewports from an isolated project copy.
## The state service always uses MemoryFiles; only explicit --qa-output writes PNGs.
## Example:
##   Godot_v4.8-stable_win64_console.exe --headless --path <isolated-project>
##     --script res://tests/qa/capture_viewports.gd -- --qa-output=<white-listed-dir> --qa-size=960x540

const MainScene := preload("res://game/scenes/Main.tscn")
const Service := preload("res://game/scripts/state/state_service.gd")
const Store := preload("res://game/scripts/state/save_store.gd")
const Memory := preload("res://tests/fixtures/state/memory_files.gd")

const ROWS := ["r0c0", "r0c1", "r0c2", "r1c0", "r1c1", "r1c2"]
const TILE := {"tile_id": "r0c0"}
const EXPANSION := {"expansion_id": "expansion_row_01"}

var _next_id := 1
var _pending := false
var _reply: Dictionary = {}
var _checks := 0
var _failures := 0
var _output_dir := ""
var _viewport_size := Vector2i(960, 540)


func _initialize() -> void:
	if DisplayServer.get_name() == "headless":
		print("TASK-003-QA-PREP viewport=blocked reason=headless_renderer checks=0 failures=0")
		quit(2)
		return
	_output_dir = _arg_value("--qa-output=")
	if _output_dir.is_empty():
		_output_dir = OS.get_environment("DSH_QA_OUTPUT")
	if _output_dir.is_empty():
		print("TASK-003-QA-PREP viewport=blocked reason=missing_qa_output checks=0 failures=0")
		quit(2)
		return
	var requested_size := _arg_value("--qa-size=")
	if requested_size.is_empty():
		requested_size = OS.get_environment("DSH_QA_SIZE")
	_parse_size(requested_size)
	if DirAccess.make_dir_recursive_absolute(_output_dir) != OK and not DirAccess.dir_exists_absolute(_output_dir):
		push_error("TASK-003-QA-PREP viewport: cannot create explicit QA output directory")
		quit(1)
		return
	await _run_capture_sequence()


func _run_capture_sequence() -> void:
	var initial_files := Memory.new()
	var initial_service := Service.new(Store.new(initial_files))
	await _capture(initial_service, "initial")

	var mature_context := _prepared_service(false)
	await _capture(mature_context, "mature")

	var expansion_context := _prepared_service(true)
	await _capture(expansion_context, "expansion")

	print("TASK-003-QA-PREP viewport checks=%d failures=%d size=%dx%d output=%s" % [
		_checks, _failures, _viewport_size.x, _viewport_size.y, _output_dir])
	quit(0 if _failures == 0 else 1)


func _arg_value(prefix: String) -> String:
	for arg in OS.get_cmdline_args():
		if str(arg).begins_with(prefix):
			return str(arg).substr(prefix.length())
	return ""


func _parse_size(value: String) -> void:
	if value.is_empty() or not value.contains("x"):
		return
	var parts := value.to_lower().split("x")
	if parts.size() != 2:
		return
	var width := int(parts[0])
	var height := int(parts[1])
	if width >= 320 and height >= 180 and width <= 3840 and height <= 2160:
		_viewport_size = Vector2i(width, height)


func _new_id() -> String:
	var id := "20000000-0000-4000-8000-%012d" % _next_id
	_next_id += 1
	return id


func _send(service: Service, kind: String, payload: Dictionary) -> bool:
	var request := {
		"protocol_version": 1,
		"action_id": service.new_action_id(),
		"type": kind,
		"expected_revision": service.get_snapshot().state_revision,
		"payload": payload,
	}
	var result := service.submit_action(request)
	if not result.get("accepted", false):
		push_error("TASK-003-QA-PREP viewport action failed: %s %s" % [kind, result.get("error_code")])
		_failures += 1
		return false
	return true


func _prepared_service(with_expansion: bool) -> Service:
	var service := Service.new(Store.new(Memory.new()))
	var started := service.start()
	print("TASK-003-QA-PREP viewport prepared_start accepted=%s status=%s error=%s revision=%s" % [
		started.get("accepted", false), started.get("status", ""), started.get("error_code"),
		started.get("state_revision")])
	if not started.get("accepted", false):
		_failures += 1
		return service
	for tile_id in ROWS:
		_send(service, "till_tile", {"tile_id": tile_id})
		_send(service, "plant_radish", {"tile_id": tile_id})
	for day_index in range(2):
		for tile_id in ROWS:
			_send(service, "water_tile", {"tile_id": tile_id})
		_send(service, "advance_day", {"amount": 1})
	if with_expansion:
		for tile_id in ROWS:
			_send(service, "harvest_crop", {"tile_id": tile_id})
		_send(service, "sell_produce", {"item_id": "radish", "quantity": 6})
		_send(service, "buy_seed", {"item_id": "seed_radish", "quantity": 6})
		for tile_id in ROWS:
			_send(service, "plant_radish", {"tile_id": tile_id})
		for day_index in range(2):
			for tile_id in ROWS:
				_send(service, "water_tile", {"tile_id": tile_id})
			_send(service, "advance_day", {"amount": 1})
		for tile_id in ROWS:
			_send(service, "harvest_crop", {"tile_id": tile_id})
		_send(service, "sell_produce", {"item_id": "radish", "quantity": 6})
		_send(service, "purchase_expansion", EXPANSION)
	return service


func _capture(service: Service, label: String) -> void:
	var scene := MainScene.instantiate()
	if scene == null:
		_failures += 1
		return
	_check(scene.has_method("set_state_service"), label + " scene injection method")
	_check(scene.set_state_service(service), label + " service injected before tree")
	if scene.has_signal("operation_finished"):
		scene.operation_finished.connect(_operation_finished)
	_pending = true
	_reply = {}
	get_root().add_child(scene)
	await process_frame
	var viewport := scene.get_viewport()
	_check(viewport != null, label + " viewport available")
	if viewport == null:
		_pending = false
		return
	viewport.size = _viewport_size
	var frames := 0
	while _pending and frames < 600:
		await process_frame
		frames += 1
	_check(not _pending, label + " startup completed")
	_check(not scene.current_snapshot().is_empty(), label + " snapshot available")
	if not _pending and not scene.current_snapshot().is_empty():
		var path := _output_dir.path_join("%s_%dx%d.png" % [label, _viewport_size.x, _viewport_size.y])
		var image := scene.get_viewport().get_texture().get_image()
		_check(image.save_png(path) == OK, label + " viewport PNG saved")
	if is_instance_valid(scene):
		scene.queue_free()
		await process_frame


func _operation_finished(_operation: String, result: Dictionary) -> void:
	_reply = result.duplicate(true)
	_pending = false


func _check(ok: bool, label: String) -> void:
	_checks += 1
	if not ok:
		_failures += 1
		push_error("TASK-003-QA-PREP viewport: " + label)
