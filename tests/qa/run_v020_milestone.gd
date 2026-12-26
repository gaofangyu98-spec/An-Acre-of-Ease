extends SceneTree
## TASK-023-V020-QA-MILESTONE / v0.2.0 / context_revision 10.
## Full isolated milestone regression for the WorldMain prototype.
## This script uses MemoryFiles for gameplay/compatibility checks and never opens
## a player user:// save. Native three-slot I/O is exercised by the companion
## run_v020_native_io.gd in a separate redirected APPDATA process.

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
const ALL_ROWS := ["r0c0", "r0c1", "r0c2", "r1c0", "r1c1", "r1c2", "r2c0", "r2c1", "r2c2"]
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
	_test_geometry_contract()
	_test_scene_contract()
	await _test_world_runtime()
	await _test_keyboard_farm_and_locks()
	await _test_v1_compatibility()
	_test_economy_routes()
	_finish()


func _check(ok: bool, label: String) -> void:
	_checks += 1
	if not ok:
		_failures += 1
		push_error("TASK-023-V020-QA-MILESTONE: " + label)


func _test_input_map() -> void:
	for action in INPUT_ACTIONS:
		_check(InputMap.has_action(action), "InputMap has " + action)
	_check(_has_key("move_up", KEY_UP) and _has_key("move_up", KEY_W), "move_up has Up/W")
	_check(_has_key("move_down", KEY_DOWN) and _has_key("move_down", KEY_S), "move_down has Down/S")
	_check(_has_key("move_left", KEY_LEFT) and _has_key("move_left", KEY_A), "move_left has Left/A")
	_check(_has_key("move_right", KEY_RIGHT) and _has_key("move_right", KEY_D), "move_right has Right/D")
	_check(_has_key("interact_action", KEY_E) and _has_key("interact_action", KEY_SPACE), "E/Space mapping")
	_check(_has_key("ledger_toggle", KEY_TAB), "Tab mapping")
	_check(_has_key("confirm_action", KEY_ENTER), "Enter mapping")
	_check(_has_key("cancel_action", KEY_ESCAPE), "Escape mapping")
	_check(_has_key("tool_till", KEY_1) and _has_key("tool_plant", KEY_2), "tool 1/2 mapping")
	_check(_has_key("tool_water", KEY_3) and _has_key("tool_harvest", KEY_4), "tool 3/4 mapping")


func _has_key(action: String, key: Key) -> bool:
	if not InputMap.has_action(action):
		return false
	for event in InputMap.action_get_events(action):
		if event is InputEventKey and (event.keycode == key or event.physical_keycode == key):
			return true
	return false


func _test_geometry_contract() -> void:
	_check(Grid.TILE == 64, "tile size 64")
	_check(Grid.MAP_SIZE == Vector2i(24, 16), "map size 24x16")
	_check(Grid.WORLD_SIZE == Vector2i(1536, 1024), "world size 1536x1024")
	_check(Grid.SPAWN == Vector2i(8, 7), "spawn cell (8,7)")
	_check(Grid.FIRST_PLOT == Vector2i(10, 7), "first plot cell (10,7)")
	_check(Grid.REACH == 80.0, "reach radius 80")
	for y in Grid.ROWS:
		for x in Grid.COLUMNS:
			var cell := Vector2i(x, y)
			_check(Grid.plot_at(Grid.plot_center(cell)) == cell, "plot center maps r%dc%d" % [y, x])
	_check(Grid.plot_at(Grid.center(Vector2i(11, 7))) == Grid.NONE, "aisle gap is not a plot")
	_check(Grid.plot_at(Vector2(-1, -1)) == Grid.NONE, "outside map is not a plot")
	var target := Grid.plot_center(Vector2i(0, 0))
	_check(Grid.within_reach(target + Vector2(-79, 0), Vector2i(0, 0)), "79 px reachable")
	_check(Grid.within_reach(target + Vector2(-80, 0), Vector2i(0, 0)), "80 px reachable")
	_check(not Grid.within_reach(target + Vector2(-81, 0), Vector2i(0, 0)), "81 px not reachable")
	var left := Grid.plot_center(Vector2i(0, 0))
	var right := Grid.plot_center(Vector2i(1, 0))
	var midpoint := (left + right) * 0.5
	_check(Grid.nearest(midpoint, Vector2.RIGHT) == Vector2i(1, 0), "facing breaks equal tie right")
	_check(Grid.nearest(midpoint, Vector2.LEFT) == Vector2i(0, 0), "facing breaks equal tie left")
	_check(Grid.nearest(midpoint, Vector2.UP) == Vector2i(0, 0), "lexical tie fallback stable")
	_check(Grid.nearest(Grid.center(Grid.SPAWN), Vector2.RIGHT) == Grid.NONE, "spawn has no target")


func _test_scene_contract() -> void:
	_check(ResourceLoader.exists("res://game/scenes/WorldMain.tscn"), "WorldMain exists")
	var packed := ResourceLoader.load("res://game/scenes/WorldMain.tscn") as PackedScene
	_check(packed != null, "WorldMain loads")
	if packed == null:
		return
	var scene := packed.instantiate() as Node2D
	_check(scene != null, "WorldMain instantiates")
	if scene == null:
		return
	for method in ["set_state_service", "current_snapshot", "current_panel", "current_target", "is_busy"]:
		_check(scene.has_method(method), "WorldMain exposes " + method)
	_check(scene.has_signal("operation_finished"), "operation_finished signal exists")
	var player := scene.get_node_or_null("Player") as CharacterBody2D
	var camera := scene.get_node_or_null("Player/Camera2D") as Camera2D
	var map := scene.get_node_or_null("Map") as StaticBody2D
	var interface := scene.get_node_or_null("Interface") as CanvasLayer
	_check(player != null, "Player is CharacterBody2D")
	_check(camera != null and camera.get_parent() == player, "Camera follows Player")
	_check(map != null and map.get_script() != null, "Map is scripted StaticBody2D")
	_check(interface != null, "HUD parent is CanvasLayer")
	if camera != null:
		_check(camera.limit_left == 0 and camera.limit_top == 0 and camera.limit_right == 1536 and camera.limit_bottom == 1024,
			"camera limits match map")
	if interface != null:
		_check(interface.get_node_or_null("HUD") != null and interface.get_node_or_null("ModalLayer") != null,
			"HUD and ModalLayer present")
	scene.free()


func _test_world_runtime() -> void:
	var context: Dictionary = await _spawn_main()
	if context.is_empty():
		return
	var player := _main.get_node("Player") as CharacterBody2D
	var camera := _main.get_node("Player/Camera2D") as Camera2D
	var map := _main.get_node("Map") as StaticBody2D
	var snapshot: Dictionary = _main.current_snapshot()
	_check(snapshot.state_revision == 0 and snapshot.time.day == 1, "runtime starts day 1 revision 0")
	_check(snapshot.economy.gold == 0 and snapshot.economy.items.seed_radish == 6, "runtime starts 0 gold/6 seeds")
	_check(_v1_shape(snapshot), "runtime snapshot is strict 11-root v1")
	_check(player.position == Grid.center(Grid.SPAWN), "player starts at spawn")
	_check(map.get_child_count() == 13, "map has 4 borders plus 9 plot colliders")
	_check(camera.get_parent() == player and camera.limit_right == 1536 and camera.limit_bottom == 1024,
		"camera follows and stays inside 1536x1024")

	# Actual InputMap action press probes: each action must move the player, not just exist textually.
	for action in ["move_right", "move_left", "move_up", "move_down"]:
		player.position = Grid.center(Grid.SPAWN)
		var before := player.position
		Input.action_press(action)
		for _frame in range(6):
			await physics_frame
		Input.action_release(action)
		await physics_frame
		_check(player.position.distance_to(before) > 0.1, "Input action moves player: " + action)
		_check(player.velocity.length() <= FarmerSpeed() + 0.1, "Input speed bounded: " + action)

	# Diagonal normalization is checked at the production player API and at runtime velocity.
	player.position = Grid.center(Grid.SPAWN)
	player.step(Vector2(1, 1), 1.0 / 60.0)
	_check(player.velocity.length() <= FarmerSpeed() + 0.1, "diagonal velocity <= 160")
	_check(player.position.distance_to(Grid.center(Grid.SPAWN)) <= 160.0 / 60.0 + 0.2,
		"diagonal displacement is normalized")

	# Four map boundaries and one field wall.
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
	var wall_start := Grid.plot_center(Vector2i(0, 0)) + Vector2(-96, 0)
	player.position = wall_start
	await _walk_steps(player, Vector2.RIGHT, 80)
	_check(player.position.x <= Grid.plot_center(Vector2i(0, 0)).x - 47.5, "plot collider blocks crossing field")

	# Use the same serial physics-frame corridor route as the Client retry evidence.
	# This exercises InputMap movement and never drives a straight line through a plot.
	player.position = Grid.center(Grid.SPAWN)
	player.stop()
	await process_frame
	await _hold_action("move_right", 32)
	_check(_main.current_target() == "r0c0", "reachable target selected r0c0")
	await _hold_action("move_up", 24)
	await _hold_action("move_right", 48)
	await _hold_action("move_down", 24)
	_check(_main.current_target() == "r0c1", "reachable target selected r0c1")
	await _hold_action("move_up", 24)
	await _hold_action("move_right", 48)
	await _hold_action("move_down", 24)
	_check(_main.current_target() == "r0c2", "reachable target selected r0c2")
	await _hold_action("move_down", 24)
	_check(_main.current_target() == "r1c2", "reachable target selected r1c2")
	await _hold_action("move_down", 48)
	await _hold_action("move_left", 48)
	await _hold_action("move_up", 48)
	_check(_main.current_target() == "r1c1", "reachable target selected r1c1")
	await _hold_action("move_down", 48)
	await _hold_action("move_left", 48)
	await _hold_action("move_up", 48)
	_check(_main.current_target() == "r1c0", "reachable target selected r1c0")
	await _hold_action("move_down", 24)
	_check(_main.current_target() == "r2c0", "reachable target selected r2c0")
	await _hold_action("move_down", 48)
	await _hold_action("move_right", 48)
	await _hold_action("move_up", 48)
	_check(_main.current_target() == "r2c1", "reachable target selected r2c1")
	await _hold_action("move_down", 48)
	await _hold_action("move_right", 48)
	await _hold_action("move_up", 48)
	_check(_main.current_target() == "r2c2", "reachable target selected r2c2")
	_check(camera.get_parent() == player, "camera remains parented after route")

	# Mouse is auxiliary: a far click must not submit, a near click only selects.
	player.position = Grid.center(Grid.SPAWN)
	_main._sync_target()
	var before_far: int = _main.current_snapshot().state_revision
	_send_mouse_click(Grid.plot_center(Vector2i(0, 0)))
	await process_frame
	_check(_main.current_snapshot().state_revision == before_far, "far mouse click does not submit")
	player.position = Vector2(620, 480)
	_main._sync_target()
	var before_near: int = _main.current_snapshot().state_revision
	_send_mouse_click(Grid.plot_center(Vector2i(0, 0)))
	await process_frame
	_check(_main.current_snapshot().state_revision == before_near, "near mouse click selects only")
	_check(_main.current_target() == "r0c0", "near mouse click selects r0c0")
	await _teardown_main()


func FarmerSpeed() -> float:
	return 160.0


func _test_keyboard_farm_and_locks() -> void:
	var context: Dictionary = await _spawn_main()
	if context.is_empty():
		return
	var player := _main.get_node("Player") as CharacterBody2D
	player.position = Vector2(620, 480)
	player.facing = Vector2.LEFT
	_main._sync_target()
	_check(_main.current_target() == "r0c0", "keyboard farm setup selects first plot")

	_send_key(KEY_1)
	_check(_main._tool == 0, "1 selects till")
	var revision := int(_main.current_snapshot().state_revision)
	_operation_done = false
	_send_key(KEY_E, true)
	_send_key(KEY_E, true, true)
	_check(await _wait_for_operation(), "E till operation completes")
	_check(_last_operation == "till_tile" and _last_result.get("accepted", false), "E tills selected plot")
	_check(_main.current_snapshot().state_revision == revision + 1, "E edge commits one revision")
	_send_key(KEY_E, false)

	_send_key(KEY_2)
	_operation_done = false
	_send_key(KEY_SPACE, true)
	_send_key(KEY_SPACE, true, true)
	_check(await _wait_for_operation(), "Space plant operation completes")
	_check(_last_operation == "plant_radish" and _last_result.get("accepted", false), "Space plants selected plot")
	_check(_main.current_snapshot().state_revision == revision + 2, "Space edge commits one revision")
	_send_key(KEY_SPACE, false)

	_send_key(KEY_3)
	_operation_done = false
	_send_key(KEY_E, true)
	_check(await _wait_for_operation(), "E water operation completes")
	_check(_last_operation == "water_tile" and _last_result.get("accepted", false), "E waters selected plot")
	_send_key(KEY_E, false)

	# Tab opens the book; Esc closes it. Direction + Enter opens the selected page.
	_send_key(KEY_TAB)
	_check(_main.current_panel() == "ledger" and _main.overlay.book_open, "Tab opens ledger")
	_send_key(KEY_ESCAPE)
	_check(_main.current_panel().is_empty() and not _main.overlay.book_open, "Esc closes ledger")
	_send_key(KEY_TAB)
	_send_key(KEY_ENTER)
	_check(_main.current_panel() == "shop", "Enter opens initial ledger shop")
	var modal_revision := int(_main.current_snapshot().state_revision)
	_send_key(KEY_E, true)
	_send_key(KEY_E, false)
	_check(_main.current_snapshot().state_revision == modal_revision, "shop modal blocks E")
	_send_key(KEY_ESCAPE)
	_check(_main.current_panel().is_empty(), "Esc closes shop modal")

	# End the day through the visible keyboard modal and confirm Enter semantics.
	_main._journal("day")
	_check(_main.current_panel() == "day", "day modal opens")
	_operation_done = false
	_send_key(KEY_ENTER)
	_check(await _wait_for_operation(), "Enter advances day")
	_check(_last_operation == "advance_day" and _last_result.get("accepted", false), "Enter submits day action")

	# Pause and resume with Escape/Enter.
	_send_key(KEY_ESCAPE)
	_check(_main.current_panel() == "pause", "Escape opens pause")
	var pause_revision := int(_main.current_snapshot().state_revision)
	_send_key(KEY_E, true)
	_send_key(KEY_E, false)
	_check(_main.current_snapshot().state_revision == pause_revision, "pause blocks E")
	_send_key(KEY_ENTER)
	_check(_main.current_panel().is_empty(), "Enter resumes from pause")

	# Real busy lock: dispatch a valid action on untouched r0c1, then immediately
	# try movement and interaction before polling.
	player.position = Vector2(736, 480)
	player.facing = Vector2.RIGHT
	_main._sync_target()
	_check(_main.current_target() == "r0c1", "busy setup selects untouched r0c1")
	_main._tool = 0
	var busy_before := int(_main.current_snapshot().state_revision)
	_operation_done = false
	_main._use_tool()
	_send_key(KEY_D, true)
	_send_key(KEY_E, true)
	await process_frame
	_send_key(KEY_D, false)
	_send_key(KEY_E, false)
	_check(int(_main.current_snapshot().state_revision) == busy_before, "busy frame does not duplicate action")
	_check(await _wait_for_operation(), "busy operation completes")
	_check(int(_main.current_snapshot().state_revision) == busy_before + 1, "busy operation commits once")

	# Save/write and explicit protection locks stop world interaction.
	var lock_before := int(_main.current_snapshot().state_revision)
	_main._pending_exit = true
	_main._refresh_locks()
	var lock_position := player.position
	_send_key(KEY_D, true)
	_send_key(KEY_E, true)
	await physics_frame
	_send_key(KEY_D, false)
	_send_key(KEY_E, false)
	_check(player.position == lock_position, "pending save lock stops movement")
	_check(int(_main.current_snapshot().state_revision) == lock_before, "pending save lock stops action")
	_main._pending_exit = false
	_main._write_blocked = true
	_main._refresh_locks()
	_send_key(KEY_E, true)
	_send_key(KEY_E, false)
	_check(int(_main.current_snapshot().state_revision) == lock_before, "write protection lock stops action")
	_main._write_blocked = false
	_main._refresh_locks()
	await _teardown_main()


func _test_v1_compatibility() -> void:
	var initial_text := FileAccess.get_file_as_string(INITIAL_FIXTURE)
	var watered_text := FileAccess.get_file_as_string(WATERED_FIXTURE)
	_check(not initial_text.is_empty() and not watered_text.is_empty(), "v1 fixtures readable")
	var initial_state := Codec.decode(initial_text).state as Dictionary
	var watered_state := Codec.decode(watered_text).state as Dictionary
	_check(initial_state != null and watered_state != null, "v1 fixtures decode")
	_check(_v1_shape(initial_state) and _v1_shape(watered_state), "fixtures retain 11 roots")

	var initial_files := Memory.new()
	initial_files.slots[Memory.MAIN] = initial_text
	var initial_context: Dictionary = await _spawn_main(initial_files.slots)
	if not initial_context.is_empty():
		_check(initial_context.state_revision == initial_state.state_revision and initial_context.time.day == initial_state.time.day,
			"WorldMain directly reads initial v1")
		var before_move: Dictionary = _main.current_snapshot()
		var publishes := initial_files.publishes
		var player := _main.get_node("Player") as CharacterBody2D
		player.step(Vector2.RIGHT, 0.25)
		await physics_frame
		_check(_main.current_snapshot() == before_move, "movement preserves old v1 snapshot")
		_check(initial_files.publishes == publishes, "movement does not write MemoryFiles")
		_check(_v1_shape(_main.current_snapshot()), "moving old v1 keeps 11 roots")
	await _teardown_main()

	var service_files := Memory.new()
	service_files.slots[Memory.MAIN] = watered_text
	var service := Service.new(Store.new(service_files))
	var started := service.start()
	_check(started.accepted and started.status == "loaded", "watered v1 loads directly")
	var before_revision := int(started.snapshot.state_revision)
	var advanced := _submit_direct(service, "advance_day", {"amount": 1})
	_check(advanced.accepted and advanced.state_revision == before_revision + 1, "old v1 accepts normal action")
	_check(_v1_shape(advanced.snapshot), "post-action old v1 retains 11 roots")
	var reloaded := Service.new(Store.new(service_files)).load_game()
	_check(reloaded.accepted and reloaded.snapshot == advanced.snapshot, "old v1 reloads exact post-action state")
	_check(service_files.publishes == 1, "old v1 normal action publishes once")

	# Extra transient root fields are rejected and cannot be silently migrated.
	var bad: Dictionary = advanced.snapshot.duplicate(true)
	bad["player_position"] = [1, 2]
	bad.checksum = Codec.checksum(bad)
	var decoded := Codec.decode(Codec.encode(bad))
	_check(decoded.status == "corrupt" and decoded.reason == "fields", "transient root extension rejected")


func _test_economy_routes() -> void:
	_test_route(true)
	_test_route(false)


func _test_route(with_order: bool) -> void:
	var files := Memory.new()
	var service := Service.new(Store.new(files))
	var started := service.start()
	_check(started.accepted, "economy route starts isolated state")
	for cycle in range(2):
		for tile_id in ROWS:
			if cycle == 0:
				_accept_direct(service, "till_tile", {"tile_id": tile_id}, "route till " + tile_id)
			_accept_direct(service, "plant_radish", {"tile_id": tile_id}, "route plant " + tile_id)
		for day_index in range(2):
			for tile_id in ROWS:
				_accept_direct(service, "water_tile", {"tile_id": tile_id}, "route water " + tile_id)
			_accept_direct(service, "advance_day", {"amount": 1}, "route advance")
			if day_index == 1:
				for tile_id in ROWS:
					_accept_direct(service, "harvest_crop", {"tile_id": tile_id}, "route harvest " + tile_id)
		if cycle == 0 and with_order:
			_accept_direct(service, "fulfill_order", ORDER, "route fulfill order")
			_reject_direct(service, "fulfill_order", ORDER, "ORDER_ALREADY_SETTLED", "route repeated order")
			_accept_direct(service, "sell_produce", {"item_id": "radish", "quantity": 3}, "route sell remainder")
		else:
			_accept_direct(service, "sell_produce", {"item_id": "radish", "quantity": 6}, "route sell crop")
		if cycle == 0:
			_check(service.get_snapshot().economy.gold == (33 if with_order else 30), "first route balance")
			_accept_direct(service, "buy_seed", SIX_SEEDS, "route buy six seeds")
			_check(service.get_snapshot().economy.gold == (21 if with_order else 18), "replant balance")
		else:
			_check(service.get_snapshot().economy.gold == (51 if with_order else 48), "second route balance")
	var expanded := _accept_direct(service, "purchase_expansion", EXPANSION, "route expansion")
	_check(expanded.snapshot.economy.gold == (15 if with_order else 12), "expansion balance")
	_check(expanded.snapshot.economy.items.seed_radish == 3, "expansion grants three seeds")
	var unlocked := 0
	for tile: Dictionary in expanded.snapshot.farm.tiles:
		unlocked += int(tile.unlocked)
	_check(unlocked == 9, "expansion opens all nine plots")
	_reject_direct(service, "purchase_expansion", EXPANSION, "EXPANSION_ALREADY_PURCHASED", "repeated expansion")


func _spawn_main(slots: Dictionary = {}) -> Dictionary:
	_files = Memory.new()
	_files.slots = slots.duplicate(true)
	_service = Service.new(Store.new(_files))
	_main = MainScene.instantiate() as Node2D
	_check(_main != null, "WorldMain runtime instantiate")
	if _main == null:
		return {}
	_check(not _main.is_inside_tree(), "service injection before tree")
	_check(_main.set_state_service(_service), "isolated service injection accepted")
	_operation_done = false
	_last_operation = ""
	_last_result = {}
	_main.operation_finished.connect(_operation_finished)
	get_root().add_child(_main)
	_check(await _wait_for_operation(), "WorldMain startup completes")
	_check(not _main.is_busy(), "WorldMain startup idle")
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
		await physics_frame


func _hold_action(action: String, frames: int) -> void:
	Input.action_press(action)
	for _frame in range(frames):
		await physics_frame
	Input.action_release(action)
	await physics_frame
	await physics_frame


func _walk_to(player: CharacterBody2D, target: Vector2, label: String) -> bool:
	var frames := 0
	while player.position.distance_to(target) > 3.0 and frames < 2400:
		player.step((target - player.position).normalized(), 1.0 / 60.0)
		await physics_frame
		frames += 1
	var ok := player.position.distance_to(target) <= 3.0
	_check(ok, label + " reached in " + str(frames) + " frames")
	return ok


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


func _send_mouse_click(world_point: Vector2) -> void:
	var screen_point := _main.get_viewport().get_canvas_transform() * world_point
	var press := InputEventMouseButton.new()
	press.button_index = MOUSE_BUTTON_LEFT
	press.position = screen_point
	press.global_position = screen_point
	press.pressed = true
	_main._unhandled_input(press)
	var release := InputEventMouseButton.new()
	release.button_index = MOUSE_BUTTON_LEFT
	release.position = screen_point
	release.global_position = screen_point
	release.pressed = false
	_main._unhandled_input(release)


func _v1_shape(snapshot: Dictionary) -> bool:
	if snapshot.is_empty() or snapshot.keys().size() != ROOT_FIELDS.size():
		return false
	for field in ROOT_FIELDS:
		if not snapshot.has(field):
			return false
	return snapshot.save_version == 1 and snapshot.checksum == Codec.checksum(snapshot)


func _new_id() -> String:
	var id := "30000000-0000-4000-8000-%012d" % _next_id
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
	_check(result.get("snapshot") == before and service.get_snapshot() == before, label + " leaves state unchanged")
	return result


func _finish() -> void:
	print("TASK-023-V020-QA-MILESTONE checks=%d failures=%d" % [_checks, _failures])
	quit(0 if _failures == 0 else 1)
