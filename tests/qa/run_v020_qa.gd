extends SceneTree
## TASK-022-V020-QA-PREP / v0.2.0 / context_revision 10.
## Headless contract and scenario checks for the v0.2 world prototype.
## Run only from a whitelisted v0.2 project copy with run_v020_isolated.ps1.
## WorldMain receives the same StateService with MemoryFiles used by v1 tests;
## this script never opens a player user:// save.

const Grid := preload("res://game/scripts/gameplay/world_grid.gd")
const MainScene := preload("res://game/scenes/WorldMain.tscn")
const Service := preload("res://game/scripts/state/state_service.gd")
const Store := preload("res://game/scripts/state/save_store.gd")
const State := preload("res://game/scripts/state/game_state.gd")
const Codec := preload("res://game/scripts/state/save_codec.gd")
const Memory := preload("res://tests/fixtures/state/memory_files.gd")

const INITIAL_FIXTURE := "res://tests/fixtures/state/initial_v1.json"
const WATERED_FIXTURE := "res://tests/fixtures/state/watered_v1.json"
const ROWS := ["r0c0", "r0c1", "r0c2", "r1c0", "r1c1", "r1c2"]
const ORDER := {"order_id": "order_radish_01"}
const EXPANSION := {"expansion_id": "expansion_row_01"}
const SIX_SEEDS := {"item_id": "seed_radish", "quantity": 6}
const ROOT_FIELDS := [
	"schema_id", "save_version", "save_id", "state_revision", "time", "weather",
	"economy", "farm", "orders", "recent_action_ids", "checksum",
]
const INPUT_ACTIONS := [
	"move_up", "move_down", "move_left", "move_right", "interact_action",
	"ledger_toggle", "confirm_action", "cancel_action", "tool_till", "tool_plant",
	"tool_water", "tool_harvest",
]

var _checks := 0
var _failures := 0
var _next_id := 1
var _main: Node2D
var _service: Service
var _files: Memory
var _operation_done := false
var _last_operation := ""
var _last_result: Dictionary = {}


func _initialize() -> void:
	_test_input_map()
	_test_world_geometry()
	_test_scene_contract()
	await _test_world_runtime()
	await _test_v1_compatibility()
	_test_economy_routes()
	_finish()


func _check(ok: bool, label: String) -> void:
	_checks += 1
	if not ok:
		_failures += 1
		push_error("TASK-022-V020-QA-PREP: " + label)


func _test_input_map() -> void:
	for action in INPUT_ACTIONS:
		_check(InputMap.has_action(action), "InputMap has " + action)
	_check(_has_key("move_up", KEY_UP) and _has_key("move_up", KEY_W), "move_up has Up and W")
	_check(_has_key("move_down", KEY_DOWN) and _has_key("move_down", KEY_S), "move_down has Down and S")
	_check(_has_key("move_left", KEY_LEFT) and _has_key("move_left", KEY_A), "move_left has Left and A")
	_check(_has_key("move_right", KEY_RIGHT) and _has_key("move_right", KEY_D), "move_right has Right and D")
	_check(_has_key("interact_action", KEY_E) and _has_key("interact_action", KEY_SPACE),
		"interact_action has E and Space")
	_check(_has_key("ledger_toggle", KEY_TAB), "ledger_toggle has Tab")
	_check(_has_key("confirm_action", KEY_ENTER), "confirm_action has Enter")
	_check(_has_key("cancel_action", KEY_ESCAPE), "cancel_action has Escape")
	_check(_has_key("tool_till", KEY_1) and _has_key("tool_plant", KEY_2), "tool 1/2 mappings")
	_check(_has_key("tool_water", KEY_3) and _has_key("tool_harvest", KEY_4), "tool 3/4 mappings")


func _has_key(action: String, key: Key) -> bool:
	if not InputMap.has_action(action):
		return false
	for event in InputMap.action_get_events(action):
		if event is InputEventKey and (event.keycode == key or event.physical_keycode == key):
			return true
	return false


func _test_world_geometry() -> void:
	_check(Grid.TILE == 64, "world tile is 64 px")
	_check(Grid.MAP_SIZE == Vector2i(24, 16), "world map is 24x16")
	_check(Grid.WORLD_SIZE == Vector2i(1536, 1024), "world size is 1536x1024")
	_check(Grid.SPAWN == Vector2i(8, 7), "spawn cell is (8,7)")
	_check(Grid.FIRST_PLOT == Vector2i(10, 7), "first plot cell is (10,7)")
	_check(Grid.REACH == 80.0, "interaction radius is 80 px")
	for y in range(Grid.ROWS):
		for x in range(Grid.COLUMNS):
			var cell := Vector2i(x, y)
			_check(Grid.plot_at(Grid.plot_center(cell)) == cell,
				"plot center maps to r%dc%d" % [y, x])
	_check(Grid.plot_at(Grid.center(Vector2i(11, 7))) == Grid.NONE,
		"aisle gap is not a plot")
	_check(Grid.plot_at(Vector2(-1, -1)) == Grid.NONE, "outside map is not a plot")
	var target := Grid.plot_center(Vector2i(0, 0))
	_check(Grid.within_reach(target + Vector2(-79, 0), Vector2i(0, 0)), "79 px is reachable")
	_check(Grid.within_reach(target + Vector2(-80, 0), Vector2i(0, 0)), "80 px boundary is reachable")
	_check(not Grid.within_reach(target + Vector2(-81, 0), Vector2i(0, 0)), "81 px is out of reach")
	var left := Grid.plot_center(Vector2i(0, 0))
	var right := Grid.plot_center(Vector2i(1, 0))
	var midpoint := (left + right) * 0.5
	_check(Grid.nearest(midpoint, Vector2.RIGHT) == Vector2i(1, 0),
		"equal-distance target prefers facing direction")
	_check(Grid.nearest(midpoint, Vector2.LEFT) == Vector2i(0, 0),
		"reverse facing direction changes equal-distance target")
	_check(Grid.nearest(midpoint, Vector2.UP) == Vector2i(0, 0),
		"equal-distance fallback is stable lexical tile order")
	_check(Grid.nearest(Grid.center(Grid.SPAWN), Vector2.RIGHT) == Grid.NONE,
		"spawn has no target beyond reach")
	_check(Grid.nearest(Grid.plot_center(Vector2i(2, 2)) + Vector2(0, 80), Vector2.UP) == Vector2i(2, 2),
		"expanded-row target remains selectable at boundary")


func _test_scene_contract() -> void:
	_check(ResourceLoader.exists("res://game/scenes/WorldMain.tscn"), "WorldMain scene exists")
	var packed := ResourceLoader.load("res://game/scenes/WorldMain.tscn") as PackedScene
	_check(packed != null, "WorldMain loads as PackedScene")
	if packed == null:
		return
	var scene := packed.instantiate() as Node2D
	_check(scene != null, "WorldMain instantiates")
	if scene == null:
		return
	_check(scene.has_method("set_state_service"), "WorldMain exposes state injection")
	_check(scene.has_method("current_snapshot"), "WorldMain exposes snapshot observation")
	_check(scene.has_method("current_panel"), "WorldMain exposes panel observation")
	_check(scene.has_signal("operation_finished"), "WorldMain exposes operation_finished")
	var player := scene.get_node_or_null("Player") as CharacterBody2D
	var camera := scene.get_node_or_null("Player/Camera2D") as Camera2D
	var map := scene.get_node_or_null("Map") as StaticBody2D
	var interface := scene.get_node_or_null("Interface") as CanvasLayer
	_check(player != null, "WorldMain player is CharacterBody2D")
	_check(camera != null and camera.get_parent() == player, "Camera2D follows player")
	_check(map != null, "WorldMain has static map")
	_check(interface != null, "HUD is in CanvasLayer")
	if camera != null:
		_check(camera.limit_left == 0 and camera.limit_top == 0 and
			camera.limit_right == 1536 and camera.limit_bottom == 1024,
			"Camera2D limits match map")
	if interface != null:
		_check(interface.get_node_or_null("HUD") != null and
			interface.get_node_or_null("ModalLayer") != null,
			"HUD and modal layer are separate")
	if map != null:
		_check(map.get_script() != null, "map has collision script")
	scene.free()


func _test_world_runtime() -> void:
	var context: Dictionary = await _spawn_main()
	if context.is_empty():
		return
	var snapshot: Dictionary = _main.current_snapshot()
	_check(snapshot.get("state_revision", -1) == 0, "world starts at revision zero")
	_check(snapshot.get("time", {}).get("day", -1) == 1, "world starts on day one")
	_check(snapshot.get("economy", {}).get("gold", -1) == 0 and
		snapshot.get("economy", {}).get("items", {}).get("seed_radish", -1) == 6,
		"world starts with 0 gold and 6 seeds")
	_check(_v1_shape(snapshot), "world snapshot keeps strict v1 root fields")
	var player := _main.get_node("Player") as CharacterBody2D
	var camera := _main.get_node("Player/Camera2D") as Camera2D
	var map := _main.get_node("Map") as StaticBody2D
	_check(player.position == Grid.center(Grid.SPAWN), "player starts at configured spawn")
	_check(map.get_child_count() == 13, "map has four boundary and nine plot colliders")
	_check(camera.limit_right == Grid.WORLD_SIZE.x and camera.limit_bottom == Grid.WORLD_SIZE.y,
		"runtime camera remains inside map")

	var start := player.position
	player.step(Vector2.RIGHT, 0.1)
	_check(player.position.x > start.x and player.position.y == start.y, "right movement changes only x")
	player.position = start
	player.step(Vector2(1, 1), 0.1)
	var diagonal := player.position - start
	_check(diagonal.x > 0 and diagonal.y > 0 and diagonal.length() <= 16.1,
		"diagonal movement is normalized")
	player.position = Vector2(96, 96)
	await _walk_steps(player, Vector2.LEFT, 120)
	_check(player.position.x >= 79.5, "west boundary blocks player")
	player.position = Vector2(96, 96)
	await _walk_steps(player, Vector2.UP, 120)
	_check(player.position.y >= 79.5, "north boundary blocks player")
	player.position = Vector2(1400, 800)
	await _walk_steps(player, Vector2.RIGHT, 120)
	_check(player.position.x <= 1456.5, "east boundary blocks player")
	player.position = Vector2(800, 900)
	await _walk_steps(player, Vector2.DOWN, 120)
	_check(player.position.y <= 944.5, "south boundary blocks player")
	var plot_wall_start := Grid.plot_center(Vector2i(0, 0)) + Vector2(-96, 0)
	player.position = plot_wall_start
	await _walk_steps(player, Vector2.RIGHT, 60)
	_check(player.position.x <= Grid.plot_center(Vector2i(0, 0)).x - 47.5,
		"plot collider blocks walking through a field")
	_check(camera.get_parent() == player, "camera remains parented during movement")

	# Proximity and target selection use world coordinates, never screen coordinates.
	var plot := Grid.plot_center(Vector2i(0, 0))
	player.position = plot + Vector2(-79, 0)
	_main._sync_target()
	_check(_main.current_target() == "r0c0", "79 px selects r0c0")
	player.position = plot + Vector2(-81, 0)
	_main._sync_target()
	_check(_main.current_target().is_empty(), "81 px has no selected target")
	player.position = plot + Vector2(-80, 0)
	_main._sync_target()
	_check(_main.current_target() == "r0c0", "80 px selects r0c0")

	# Tool selection remains keyboard-driven and E/Space is edge-triggered.
	_send_key(KEY_1)
	_check(_main._tool == 0, "key 1 selects till tool")
	var before_till: int = _main.current_snapshot().state_revision
	_operation_done = false
	_send_interact(KEY_E, true)
	_send_interact(KEY_E, true) # held/repeat edge must not enqueue a second action
	_check(await _wait_for_operation(), "first E action completes")
	_check(_last_operation == "till_tile" and _last_result.get("accepted", false),
		"E tills selected plot")
	_check(_main.current_snapshot().state_revision == before_till + 1,
		"held E produces one revision")
	_send_interact(KEY_E, false)
	_operation_done = false
	_send_key(KEY_2)
	_check(_main._tool == 1, "key 2 selects plant tool")
	_send_interact(KEY_SPACE, true)
	_send_interact(KEY_SPACE, true)
	_check(await _wait_for_operation(), "first Space action completes")
	_check(_last_operation == "plant_radish" and _last_result.get("accepted", false),
		"Space plants selected plot")
	_send_interact(KEY_SPACE, false)
	_check(_main.current_snapshot().state_revision == before_till + 2,
		"held Space produces one revision")

	# A modal/book and busy state must block world interaction.
	var before_modal: int = _main.current_snapshot().state_revision
	_main._journal("ledger")
	_check(_main.current_panel() == "ledger" and _main.overlay.book_open, "Tab ledger opens")
	_send_interact(KEY_E, true)
	_send_interact(KEY_E, false)
	_check(_main.current_snapshot().state_revision == before_modal, "ledger blocks E interaction")
	_main._journal("ledger")
	_main._journal("pause")
	_check(_main.current_panel() == "pause", "Escape/pause panel opens")
	_send_interact(KEY_SPACE, true)
	_send_interact(KEY_SPACE, false)
	_check(_main.current_snapshot().state_revision == before_modal, "pause blocks Space interaction")
	_main._panel()
	_main._operation = "synthetic_busy"
	_send_interact(KEY_E, true)
	_send_interact(KEY_E, false)
	_check(_main.current_snapshot().state_revision == before_modal, "busy lock blocks E interaction")
	_main._operation = ""

	# No target and locked target never dispatch an agriculture action.
	player.position = Grid.center(Grid.SPAWN)
	_main._sync_target()
	var before_far: int = _main.current_snapshot().state_revision
	_main._use_tool()
	_check(_main.current_snapshot().state_revision == before_far,
		"no-target interaction does not dispatch")
	player.position = Grid.plot_center(Vector2i(0, 2)) + Vector2(-80, 0)
	_main._sync_target()
	_check(_main.current_target() == "r2c0", "locked third-row plot is targetable")
	var before_locked: int = _main.current_snapshot().state_revision
	_main._use_tool()
	_check(_main.current_snapshot().state_revision == before_locked, "locked plot interaction does not dispatch")
	await _teardown_main()


func _spawn_main(slots: Dictionary = {}) -> Dictionary:
	_files = Memory.new()
	_files.slots = slots.duplicate(true)
	_service = Service.new(Store.new(_files))
	_main = MainScene.instantiate() as Node2D
	_check(_main != null, "WorldMain instantiated for runtime")
	if _main == null:
		return {}
	_check(not _main.is_inside_tree(), "state service injected before scene tree")
	_check(_main.set_state_service(_service), "isolated state service accepted")
	_operation_done = false
	_last_operation = ""
	_last_result = {}
	_main.operation_finished.connect(_operation_finished)
	get_root().add_child(_main)
	_check(await _wait_for_operation(), "WorldMain startup operation completed")
	_check(not _main.is_busy(), "WorldMain startup worker idle")
	return _main.current_snapshot()


func _teardown_main() -> void:
	if is_instance_valid(_main):
		_main.queue_free()
		await process_frame
	_main = null
	_service = null
	_files = null


func _walk_steps(player: CharacterBody2D, direction: Vector2, count: int) -> void:
	for _step in range(count):
		player.step(direction, 1.0 / 60.0)
		await process_frame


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


func _send_key(key: Key, pressed: bool = true, echo: bool = false) -> void:
	var event := InputEventKey.new()
	event.keycode = key
	event.physical_keycode = key
	event.pressed = pressed
	event.echo = echo
	_main._input(event)


func _send_interact(key: Key, pressed: bool) -> void:
	_send_key(key, pressed, false)


func _v1_shape(snapshot: Dictionary) -> bool:
	if snapshot.is_empty() or snapshot.keys().size() != ROOT_FIELDS.size():
		return false
	for field in ROOT_FIELDS:
		if not snapshot.has(field):
			return false
	return true


func _test_v1_compatibility() -> void:
	var initial := FileAccess.get_file_as_string(INITIAL_FIXTURE)
	var watered := FileAccess.get_file_as_string(WATERED_FIXTURE)
	_check(not initial.is_empty() and not watered.is_empty(), "v1 fixtures are readable")
	var initial_state := Codec.decode(initial).state as Dictionary
	var watered_state := Codec.decode(watered).state as Dictionary
	_check(initial_state != null and watered_state != null, "v1 fixtures decode")

	var initial_context: Dictionary = await _spawn_main({Memory.MAIN: initial})
	if not initial_context.is_empty():
		_check(initial_context.state_revision == 0 and initial_context.time.day == 1,
			"WorldMain directly reads initial v1 fixture")
		_check(_v1_shape(initial_context), "initial fixture remains 11-root v1")
		var before_move := _service.get_snapshot()
		var publish_count := _files.publishes
		var player := _main.get_node("Player") as CharacterBody2D
		player.step(Vector2.RIGHT, 0.25)
		await process_frame
		_check(_service.get_snapshot() == before_move, "movement leaves old v1 snapshot unchanged")
		_check(_service.get_snapshot().state_revision == before_move.state_revision,
			"movement does not increment revision")
		_check(_files.publishes == publish_count, "movement does not write a save")
	await _teardown_main()

	var watered_context: Dictionary = await _spawn_main({Memory.MAIN: watered})
	if not watered_context.is_empty():
		_check(watered_context.state_revision == watered_state.state_revision and
			watered_context.time.day == watered_state.time.day,
			"WorldMain directly reads watered v1 fixture")
		_check(watered_context.farm.crops.size() == 1 and watered_context.farm.crops[0].growth_days == 1,
			"watered fixture crop is preserved")
		var before_day: int = watered_context.state_revision
		var advance := _submit_direct(_service, "advance_day", {"amount": 1})
		_check(advance.accepted and advance.state_revision == before_day + 1,
			"old v1 fixture accepts a normal action")
		var reloaded := Service.new(Store.new(_files)).load_game()
		_check(reloaded.accepted and reloaded.snapshot == advance.snapshot,
			"old v1 fixture reloads exact post-action state")
		_check(_v1_shape(reloaded.snapshot), "post-action save keeps 11-root v1")
	await _teardown_main()


func _test_economy_routes() -> void:
	_test_route(true)
	_test_route(false)


func _test_route(with_order: bool) -> void:
	var files := Memory.new()
	var service := Service.new(Store.new(files))
	var started := service.start()
	_check(started.accepted, "economy route starts isolated v1 state")
	for cycle in range(2):
		for tile_id in ROWS:
			if cycle == 0:
				_accept_direct(service, "till_tile", {"tile_id": tile_id}, "route till " + tile_id)
			_accept_direct(service, "plant_radish", {"tile_id": tile_id}, "route plant " + tile_id)
		for day_index in range(2):
			for tile_id in ROWS:
				_accept_direct(service, "water_tile", {"tile_id": tile_id}, "route water")
			_accept_direct(service, "advance_day", {"amount": 1}, "route advance")
			if day_index == 1:
				for tile_id in ROWS:
					_accept_direct(service, "harvest_crop", {"tile_id": tile_id}, "route harvest")
		if cycle == 0 and with_order:
			_accept_direct(service, "fulfill_order", ORDER, "route order")
			_reject_direct(service, "fulfill_order", ORDER, "ORDER_ALREADY_SETTLED", "route repeated order")
			_accept_direct(service, "sell_produce", {"item_id": "radish", "quantity": 3}, "route sell remainder")
		else:
			_accept_direct(service, "sell_produce", {"item_id": "radish", "quantity": 6}, "route sell crop")
		if cycle == 0:
			_check(service.get_snapshot().economy.gold == (33 if with_order else 30),
				"first route balance")
			_accept_direct(service, "buy_seed", SIX_SEEDS, "route buy six seeds")
			_check(service.get_snapshot().economy.gold == (21 if with_order else 18),
				"replant route balance")
		else:
			_check(service.get_snapshot().economy.gold == (51 if with_order else 48),
				"second route balance")
	var expanded := _accept_direct(service, "purchase_expansion", EXPANSION, "route expansion")
	_check(expanded.snapshot.economy.gold == (15 if with_order else 12), "expansion balance")
	_check(expanded.snapshot.economy.items.seed_radish == 3, "expansion grants three seeds")
	var unlocked := 0
	for tile: Dictionary in expanded.snapshot.farm.tiles:
		unlocked += int(tile.unlocked)
	_check(unlocked == 9, "expansion opens all nine plots")
	_reject_direct(service, "purchase_expansion", EXPANSION, "EXPANSION_ALREADY_PURCHASED", "repeated expansion")


func _new_id() -> String:
	var id := "10000000-0000-4000-8000-%012d" % _next_id
	_next_id += 1
	return id


func _request(service: Service, kind: String, payload: Dictionary) -> Dictionary:
	return {
		"protocol_version": 1,
		"action_id": _new_id(),
		"type": kind,
		"expected_revision": service.get_snapshot().get("state_revision"),
		"payload": payload,
	}


func _submit_direct(service: Service, kind: String, payload: Dictionary) -> Dictionary:
	return service.submit_action(_request(service, kind, payload))


func _accept_direct(service: Service, kind: String, payload: Dictionary, label: String) -> Dictionary:
	var before := service.get_snapshot()
	var result := _submit_direct(service, kind, payload)
	_check(result.get("accepted", false), label + " accepted")
	_check(result.get("error_code") == null, label + " has no error")
	_check(result.get("state_revision") == before.state_revision + 1, label + " increments one revision")
	_check(result.get("snapshot") == service.get_snapshot(), label + " returns live snapshot")
	return result


func _reject_direct(service: Service, kind: String, payload: Dictionary, expected: String, label: String) -> Dictionary:
	var before := service.get_snapshot()
	var result := _submit_direct(service, kind, payload)
	_check(not result.get("accepted", false), label + " rejected")
	_check(result.get("error_code") == expected, label + " error=" + expected)
	_check(result.get("snapshot") == before and service.get_snapshot() == before,
		label + " leaves state unchanged")
	return result


func _finish() -> void:
	print("TASK-022-V020-QA-PREP checks=%d failures=%d" % [_checks, _failures])
	quit(0 if _failures == 0 else 1)
