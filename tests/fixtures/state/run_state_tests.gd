extends SceneTree
## Godot 4.8-stable --headless --path . --script res://tests/fixtures/state/run_state_tests.gd
## No native save operations: services always receive a memory-only file adapter.

const Service := preload("res://game/scripts/state/state_service.gd")
const Store := preload("res://game/scripts/state/save_store.gd")
const Codec := preload("res://game/scripts/state/save_codec.gd")
const Memory := preload("res://tests/fixtures/state/memory_files.gd")
const INITIAL := "res://tests/fixtures/state/initial_v1.json"
const WATERED := "res://tests/fixtures/state/watered_v1.json"
const ROWS := ["r0c0", "r0c1", "r0c2", "r1c0", "r1c1", "r1c2"]
const ORDER := {"order_id": "order_radish_01"}
const EXPANSION := {"expansion_id": "expansion_row_01"}
const PACK := {"item_id": "seed_radish", "quantity": 6}
const TILE := {"tile_id": "r0c0"}

var _checks := 0
var _failures := 0
var _initial: String
var _watered: String
var _files: Memory
var _service: Service


func _initialize() -> void:
	_initial = FileAccess.get_file_as_string(INITIAL)
	_watered = FileAccess.get_file_as_string(WATERED)
	_check(Codec.decode(_initial).status == "valid", "initial fixture")
	_check(Codec.decode(_watered).status == "valid", "watered fixture")
	if _failures == 0:
		_test_contract()
		_test_growth()
		_test_route(true)
		_test_route(false)
		_test_limits()
		_test_fifo()
		_test_codec()
		_test_recovery()
		_test_io_failures()
	print("TASK-003 checks=%d failures=%d" % [_checks, _failures])
	quit(0 if _failures == 0 else 1)


func _check(ok: bool, label: String) -> void:
	_checks += 1
	if not ok:
		_failures += 1
		push_error("TASK-003: " + label)


func _open(slots: Dictionary = {}) -> Dictionary:
	_files = Memory.new()
	_files.slots = slots.duplicate(true)
	_service = Service.new(Store.new(_files))
	return _service.start()


func _action(kind: String, payload: Dictionary) -> Dictionary:
	return {
		"protocol_version": 1, "action_id": _service.new_action_id(), "type": kind,
		"expected_revision": _service.get_snapshot().state_revision, "payload": payload,
	}


func _send(kind: String, payload: Dictionary, expected: String = "") -> Dictionary:
	var request := _action(kind, payload)
	var before := _service.get_snapshot()
	var result := _service.submit_action(request)
	_check(result.action_id == request.action_id, kind + " response id")
	if expected.is_empty():
		_check(result.accepted and result.error_code == null, kind + ": " + str(result.error_code))
		_check(result.state_revision == before.state_revision + 1, kind + " one revision")
		_check(result.snapshot == _service.get_snapshot(), kind + " committed snapshot")
		var reload_result := Service.new(Store.new(_files)).load_game()
		_check(reload_result.accepted and reload_result.snapshot == result.snapshot, kind + " reload")
	else:
		_check(not result.accepted and result.error_code == expected, kind + " expected " + expected)
		_check(before == _service.get_snapshot() and before == result.snapshot, kind + " rollback")
	return result


func _test_contract() -> void:
	var uninitialized := Service.new(Store.new(Memory.new()))
	_check(uninitialized.save_game().error_code == "INVALID_STATE", "uninitialized checkpoint")
	var started := _open()
	_check(_service.new_game().error_code == "INVALID_STATE", "do not overwrite active game")
	var original := Codec.decode(_initial).state as Dictionary
	original.save_id = started.snapshot.save_id
	original.checksum = Codec.checksum(original)
	_check(started.accepted and started.snapshot == original, "initial v1 state")
	started.snapshot.economy.gold = 80
	_check(_service.get_snapshot() == original, "snapshot does not alias live state")
	var bad := _action("till_tile", TILE)
	for field in bad.keys():
		var missing := bad.duplicate(true)
		missing.erase(field)
		_check(_service.submit_action(missing).error_code == "INVALID_ACTION", "missing " + field)
	bad.action_id = "not-a-uuid"
	_check(_service.submit_action(bad).error_code == "INVALID_ACTION", "bad uuid")
	_check(_service.submit_action(null).error_code == "INVALID_ACTION", "not a dictionary")
	_send("unknown", {}, "INVALID_ACTION")
	_send("till_tile", {"tile_id": "r3c0"}, "INVALID_TILE")
	_send("till_tile", {"tile_id": "r2c2"}, "TILE_LOCKED")
	_send("plant_radish", TILE, "TILE_NOT_TILLED")
	_send("plant_radish", {"tile_id": "r0c0", "crop_id": "other"}, "INVALID_CROP")
	_send("advance_day", {}, "INVALID_QUANTITY")
	_send("advance_day", {"amount": 2}, "INVALID_QUANTITY")
	for n in [0, -1, 1.0, 1.2, 100, null, "1", true, NAN, INF]:
		_send("advance_day", {"amount": n}, "INVALID_QUANTITY")
		_send("buy_seed", {"item_id": "seed_radish", "quantity": n}, "INVALID_QUANTITY")
		_send("sell_produce", {"item_id": "radish", "quantity": n}, "INVALID_QUANTITY")
	_send("buy_seed", {"item_id": "radish", "quantity": 1}, "INVALID_ITEM")
	_send("sell_produce", {"item_id": "radish", "quantity": 1}, "INSUFFICIENT_INVENTORY")
	_send("buy_seed", PACK, "INSUFFICIENT_GOLD")
	_send("fulfill_order", {"order_id": "other"}, "INVALID_ORDER")
	_send("fulfill_order", {"order_id": "order_radish_01", "quantity": 3}, "INVALID_QUANTITY")
	_send("fulfill_order", ORDER, "ORDER_REQUIREMENTS_NOT_MET")
	_send("purchase_expansion", {"expansion_id": "other"}, "INVALID_EXPANSION")
	_send("purchase_expansion", {"expansion_id": "expansion_row_01", "quantity": 1}, "INVALID_QUANTITY")
	_send("purchase_expansion", EXPANSION, "INSUFFICIENT_GOLD")
	_check(_files.publishes == 1 and _service.get_snapshot() == original, "no writes on rejects")


func _test_growth() -> void:
	_open()
	_send("till_tile", TILE)
	_send("till_tile", TILE, "INVALID_ACTION")
	_send("water_tile", TILE, "INVALID_CROP")
	_send("plant_radish", TILE)
	_send("plant_radish", TILE, "CROP_EXISTS")
	_send("advance_day", {"amount": 1})
	_check(_service.get_snapshot().farm.crops[0].growth_days == 0, "dry day")
	_send("water_tile", TILE)
	_send("water_tile", TILE, "ALREADY_WATERED")
	_send("advance_day", {"amount": 1})
	_send("harvest_crop", TILE, "CROP_NOT_MATURE")
	var wet := _open({Memory.MAIN: _watered})
	_check(wet.snapshot.time.day == 2 and wet.snapshot.farm.tiles[0].watered_today, "wet reload")
	_send("advance_day", {"amount": 1})
	_send("water_tile", TILE, "CROP_ALREADY_MATURE")
	_send("advance_day", {"amount": 1})
	var after := _send("harvest_crop", TILE).snapshot as Dictionary
	_check(after.economy.items.radish == 1 and after.farm.crops.is_empty(), "single yield")
	_check(after.farm.tiles[0].soil_state == "tilled", "retained soil")
	_send("harvest_crop", TILE, "INVALID_CROP")


func _test_route(with_order: bool) -> void:
	_open()
	for cycle in range(2):
		for id in ROWS:
			if cycle == 0:
				_send("till_tile", {"tile_id": id})
			_send("plant_radish", {"tile_id": id})
		for day_index in range(2):
			for id in ROWS:
				_send("water_tile", {"tile_id": id})
			_send("advance_day", {"amount": 1})
		for id in ROWS:
			_send("harvest_crop", {"tile_id": id})
		if cycle == 0 and with_order:
			_send("fulfill_order", ORDER)
			_send("fulfill_order", ORDER, "ORDER_ALREADY_SETTLED")
			_send("sell_produce", {"item_id": "radish", "quantity": 6}, "INSUFFICIENT_INVENTORY")
		var count := 3 if cycle == 0 and with_order else 6
		_send("sell_produce", {"item_id": "radish", "quantity": count})
		if cycle == 0:
			_check(_service.get_snapshot().economy.gold == (33 if with_order else 30), "first crop")
			_send("buy_seed", PACK)
			_check(_service.get_snapshot().economy.gold == (21 if with_order else 18), "replant")
	var second := _service.get_snapshot()
	_check(second.time.day == 5 and second.economy.gold == (51 if with_order else 48), "second crop")
	var expanded := _send("purchase_expansion", EXPANSION).snapshot as Dictionary
	_check(expanded.economy.gold == (15 if with_order else 12), "expansion payment")
	_check(expanded.economy.items.seed_radish == 3, "seed grant")
	_send("purchase_expansion", EXPANSION, "EXPANSION_ALREADY_PURCHASED")
	_send("buy_seed", PACK)
	for tile in expanded.farm.tiles:
		_check(tile.unlocked, "unlocked " + tile.tile_id)
		if tile.soil_state == "untilled":
			_send("till_tile", {"tile_id": tile.tile_id})
		_send("plant_radish", {"tile_id": tile.tile_id})
	_check(_service.get_snapshot().farm.crops.size() == 9, "full replant")


func _seal(state: Dictionary) -> String:
	state.checksum = Codec.checksum(state)
	return Codec.encode(state)


func _test_limits() -> void:
	var state := Codec.decode(_watered).state as Dictionary
	state.economy.gold = 1_000_000_000
	state.economy.items.radish = 99
	state.economy.items.seed_radish = 97
	_open({Memory.MAIN: _seal(state)})
	_send("fulfill_order", ORDER, "RESOURCE_OVERFLOW")
	_send("sell_produce", {"item_id": "radish", "quantity": 99}, "RESOURCE_OVERFLOW")
	_send("purchase_expansion", EXPANSION, "INVENTORY_FULL")
	_send("buy_seed", PACK, "INVENTORY_FULL")
	_send("advance_day", {"amount": 1})
	_send("harvest_crop", TILE, "INVENTORY_FULL")
	state.economy.gold = 198
	state.economy.items.seed_radish = 0
	_open({Memory.MAIN: _seal(state)})
	_send("till_tile", {"tile_id": "r0c1"})
	_send("plant_radish", {"tile_id": "r0c1"}, "INSUFFICIENT_SEEDS")
	_send("buy_seed", {"item_id": "seed_radish", "quantity": 99})
	_send("sell_produce", {"item_id": "radish", "quantity": 99})
	_check(_service.get_snapshot().economy.gold == 495, "max trade quantity")


func _test_fifo() -> void:
	_open()
	var first := _action("advance_day", {"amount": 1})
	_check(_service.submit_action(first).accepted, "first action")
	_check(_service.submit_action(first).error_code == "STALE_REVISION", "stale before duplicate")
	first.expected_revision = 1
	_check(_service.submit_action(first).error_code == "DUPLICATE_ACTION", "duplicate")
	for i in range(100):
		_send("advance_day", {"amount": 1})
	var loaded := _service.load_game().snapshot as Dictionary
	var ids: Array = loaded.recent_action_ids
	_check(ids.size() == 100 and first.action_id not in ids, "oldest evicted")
	first.expected_revision = 101
	first.action_id = ids[0]
	_check(_service.submit_action(first).error_code == "DUPLICATE_ACTION", "persisted oldest")
	_check(_service.get_snapshot() == loaded and loaded.time.day == 102, "rejected after reload")


func _test_codec() -> void:
	var wet := Codec.decode(_watered).state as Dictionary
	var compact := Codec.encode(wet)
	_check(Codec.decode(compact.replace('"day":2', '"day":2.0')).status == "corrupt", "float token")
	_check(Codec.decode(compact.replace('"day":2', '"day":2,"day":2')).status == "corrupt", "duplicate key")
	_check(Codec.decode(compact.replace('"gold":0', '"gold":1')).reason == "checksum", "checksum")
	for scenario in ["unknown", "missing", "version", "negative", "over", "weather", "tile", "crop", "orphan", "repeat", "locked", "order", "log"]:
		var bad := wet.duplicate(true)
		match scenario:
			"unknown": bad.extra = true
			"missing": bad.erase("time")
			"version": bad.save_version = 0
			"negative": bad.economy.gold = -1
			"over": bad.economy.items.radish = 100
			"weather": bad.weather.enabled = true
			"tile": bad.farm.tiles[1].tile_id = "r0c0"
			"crop": bad.farm.crops[0].crop_id = "other"
			"orphan": bad.farm.tiles[0].crop_instance_id = null
			"repeat": bad.farm.crops.append(bad.farm.crops[0].duplicate())
			"locked": bad.farm.tiles[8].unlocked = true
			"order": bad.orders.history.append("order_radish_01")
			"log": bad.recent_action_ids[0] = bad.recent_action_ids[1]
		_check(Codec.decode(_seal(bad)).status == "corrupt", "bad field: " + scenario)


func _test_recovery() -> void:
	var result := _open({Memory.MAIN: _watered, Memory.BAK: _initial, Memory.TMP: _initial})
	_check(result.status == "loaded" and result.state_revision == 5, "primary first")
	_check(_service.save_game().status == "verified" and _files.publishes == 0, "no checkpoint churn")
	result = _open({Memory.MAIN: "{", Memory.BAK: _initial, Memory.TMP: _watered})
	_check(result.status == "recovered_backup" and result.state_revision == 0, "backup before temp")
	_check(_files.publishes == 0, "backup load is read-only")
	_check(_service.save_game().accepted and _files.publishes == 0, "checkpoint keeps valid backup")
	_send("till_tile", TILE)
	_check(_files.read_slot(Memory.BAK).state == Codec.decode(_initial).state, "backup retained")
	result = _open({Memory.BAK: _watered})
	_check(result.status == "recovered_backup", "missing primary")
	var broken := {Memory.MAIN: "{", Memory.BAK: "[]"}
	result = _open(broken)
	_check(result.error_code == "SAVE_CORRUPT" and _files.slots == broken, "both corrupt")
	_check(not _service.new_game().accepted and _files.slots == broken, "no implicit reset")
	broken[Memory.TMP] = _watered
	result = _open(broken)
	_check(result.status == "temporary_available" and not result.accepted, "ask before temp")
	_check(not _service.confirm_temporary_recovery("wrong").accepted, "wrong confirmation")
	_check(_files.slots == broken, "preserve failed saves")
	result = _service.confirm_temporary_recovery(result.temporary_checksum)
	_check(result.status == "recovered_temporary" and result.state_revision == 5, "confirmed temp")
	var future := {Memory.MAIN: '{"save_version":2}', Memory.BAK: _initial}
	_check(_open(future).error_code == "SAVE_INCOMPATIBLE", "no downgrade via backup")
	_check(not _service.new_game().accepted and _files.slots == future, "preserve future primary")
	for other in [Memory.TMP, Memory.BAK]:
		var mixed := {Memory.MAIN: _initial, other: '{"save_version":2}'}
		_check(_open(mixed).write_blocked, "future sibling")
		_send("till_tile", TILE, "SAVE_INCOMPATIBLE")
		_check(_files.slots == mixed, "future sibling preserved")


func _test_io_failures() -> void:
	# These faults model the native adapter boundary. PowerShell/child-process
	# cases are intentionally gone after D-017; post-primary faults must report
	# the committed candidate rather than rolling memory back.
	for fault in ["unsafe_path", "write_temporary", "verify_temporary", "lock_busy", "native_save_and_swap", "timeout", "verify_primary", "verify_backup", "post_verify_backup", "commit_uncertain", "unreadable_slot"]:
		_open({Memory.MAIN: _initial})
		_files.failure = fault
		var failed := _service.submit_action(_action("till_tile", TILE))
		var committed: bool = fault in ["verify_primary", "post_verify_backup"]
		if committed:
			_check(failed.accepted and failed.error_code == null, "committed candidate " + fault)
			_check(failed.status == "saved_degraded" and failed.write_blocked, "degraded guard " + fault)
			_check(failed.snapshot.state_revision == 1, "degraded revision " + fault)
			_check(_files.read_slot(Memory.MAIN).state.state_revision == 1, "degraded primary " + fault)
		else:
			_check(not failed.accepted and failed.error_code == "SAVE_WRITE_FAILED", "failure code " + fault)
			_check(failed.status == fault, "diagnostics " + fault)
			if fault != "unreadable_slot":
				_check(_files.slots.get(Memory.MAIN, _initial) == _initial, "unchanged primary " + fault)
		# Any protected/degraded response blocks replay in the same service.
		if failed.write_blocked:
			var replay := _service.submit_action(_action("till_tile", TILE))
			_check(not replay.accepted and replay.error_code in ["SAVE_WRITE_FAILED", "SAVE_INCOMPATIBLE"], "blocked replay " + fault)
		# Simulate a process restart after the fault. Once the injected fault is
		# cleared, the disk's verified primary is the only source of truth.
		_files.failure = ""
		var restarted := Service.new(Store.new(_files)).load_game()
		_check(restarted.accepted, "restart after " + fault)
		_check(restarted.snapshot.state_revision == (1 if committed else 0), "restart revision " + fault)
