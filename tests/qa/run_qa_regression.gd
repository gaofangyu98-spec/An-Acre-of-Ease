extends SceneTree
## TASK-003-QA-PREP / v0.1.0 / context_revision 3.
## In-memory regression entry. Run only from a whitelisted isolated project copy:
##   godot --headless --path <isolated-project> --script res://tests/qa/run_qa_regression.gd
## This script never opens user:// and never depends on a production cheat/debug port.

const Service := preload("res://game/scripts/state/state_service.gd")
const Store := preload("res://game/scripts/state/save_store.gd")
const Memory := preload("res://tests/fixtures/state/memory_files.gd")

const ROWS := ["r0c0", "r0c1", "r0c2", "r1c0", "r1c1", "r1c2"]
const TILE := {"tile_id": "r0c0"}
const ORDER := {"order_id": "order_radish_01"}
const EXPANSION := {"expansion_id": "expansion_row_01"}
const SIX_SEEDS := {"item_id": "seed_radish", "quantity": 6}

var _checks := 0
var _failures := 0
var _next_id := 1


func _initialize() -> void:
	_test_initial_state()
	_test_core_growth_and_save_reload()
	_test_rules_and_revision_guards()
	_test_quantity_and_failure_rollback()
	_test_order_route()
	_test_direct_sale_route()
	_test_future_version_and_temporary_recovery()
	print("TASK-003-QA-PREP checks=%d failures=%d" % [_checks, _failures])
	quit(0 if _failures == 0 else 1)


func _check(ok: bool, label: String) -> void:
	_checks += 1
	if not ok:
		_failures += 1
		push_error("TASK-003-QA-PREP: " + label)


func _new_context() -> Dictionary:
	var files := Memory.new()
	var service := Service.new(Store.new(files))
	var started := service.start()
	_check(started.get("accepted", false), "new isolated memory save starts")
	_check(started.get("snapshot", {}).get("time", {}).get("day") == 1, "new game starts on day 1")
	return {"files": files, "service": service}


func _new_id() -> String:
	var id := "10000000-0000-4000-8000-%012d" % _next_id
	_next_id += 1
	return id


func _request(service: Service, kind: String, payload: Dictionary, forced_id: String = "") -> Dictionary:
	var snapshot := service.get_snapshot()
	return {
		"protocol_version": 1,
		"action_id": forced_id if not forced_id.is_empty() else _new_id(),
		"type": kind,
		"expected_revision": snapshot.get("state_revision"),
		"payload": payload,
	}


func _accept(service: Service, kind: String, payload: Dictionary, label: String) -> Dictionary:
	var before := service.get_snapshot()
	var result := service.submit_action(_request(service, kind, payload))
	_check(result.get("accepted", false), label + " accepted")
	_check(result.get("error_code") == null, label + " has no error")
	_check(result.get("state_revision") == before.state_revision + 1, label + " increments revision once")
	_check(result.get("snapshot") == service.get_snapshot(), label + " returns committed snapshot")
	return result


func _reject(service: Service, kind: String, payload: Dictionary, expected: String, label: String) -> Dictionary:
	var before := service.get_snapshot()
	var result := service.submit_action(_request(service, kind, payload))
	_check(not result.get("accepted", false), label + " rejected")
	_check(result.get("error_code") == expected, label + " error=" + expected)
	_check(result.get("snapshot") == before, label + " response snapshot unchanged")
	_check(service.get_snapshot() == before, label + " live snapshot unchanged")
	return result


func _grow_six(service: Service, till_first: bool) -> void:
	for tile_id in ROWS:
		var payload := {"tile_id": tile_id}
		if till_first:
			_accept(service, "till_tile", payload, "till " + tile_id)
		_accept(service, "plant_radish", payload, "plant " + tile_id)
	for day_index in range(2):
		for tile_id in ROWS:
			_accept(service, "water_tile", {"tile_id": tile_id}, "water %s/%s" % [day_index + 1, tile_id])
		_accept(service, "advance_day", {"amount": 1}, "advance day %d" % (day_index + 1))
	for tile_id in ROWS:
		_accept(service, "harvest_crop", {"tile_id": tile_id}, "harvest " + tile_id)


func _test_initial_state() -> void:
	var context := _new_context()
	var service: Service = context.service
	var snapshot := service.get_snapshot()
	_check(snapshot.state_revision == 0, "initial revision is zero")
	_check(snapshot.economy.gold == 0, "initial gold is zero")
	_check(snapshot.economy.items.seed_radish == 6, "initial seed count is six")
	_check(snapshot.economy.items.radish == 0, "initial produce count is zero")
	_check(snapshot.farm.tiles.size() == 9, "initial farm has nine tiles")
	var unlocked := 0
	var locked := 0
	for tile: Dictionary in snapshot.farm.tiles:
		unlocked += int(tile.unlocked)
		locked += int(not tile.unlocked)
	_check(unlocked == 6 and locked == 3, "initial six open and three locked")
	_check(snapshot.orders.active == ["order_radish_01"], "initial order is active")
	_check(snapshot.farm.expansion.purchased_ids.is_empty(), "initial expansion is unpurchased")
	_check(not snapshot.weather.enabled and snapshot.weather.id == "disabled", "weather is disabled")


func _test_core_growth_and_save_reload() -> void:
	var context := _new_context()
	var service: Service = context.service
	var files: Memory = context.files
	_accept(service, "till_tile", TILE, "single till")
	_accept(service, "plant_radish", TILE, "single plant")
	_accept(service, "advance_day", {"amount": 1}, "dry day")
	_check(service.get_snapshot().farm.crops[0].growth_days == 0, "dry day does not grow")
	_accept(service, "water_tile", TILE, "first water")
	_reject(service, "water_tile", TILE, "ALREADY_WATERED", "duplicate water")
	_accept(service, "advance_day", {"amount": 1}, "first wet day")
	_check(service.get_snapshot().farm.crops[0].growth_days == 1, "first wet day grows once")
	_accept(service, "water_tile", TILE, "second water")
	_accept(service, "advance_day", {"amount": 1}, "second wet day")
	_check(service.get_snapshot().farm.crops[0].growth_days == 2, "second wet day reaches maturity")
	_reject(service, "water_tile", TILE, "CROP_ALREADY_MATURE", "water mature crop")
	_reject(service, "harvest_crop", {"tile_id": "r0c1"}, "TILE_NOT_TILLED", "harvest untilled empty tile")
	var harvested := _accept(service, "harvest_crop", TILE, "harvest mature crop")
	_check(harvested.snapshot.economy.items.radish == 1, "harvest yields one radish")
	_check(harvested.snapshot.farm.tiles[0].soil_state == "tilled", "harvest retains tilled soil")
	_check(harvested.snapshot.farm.crops.is_empty(), "harvest removes crop instance")
	var restarted := Service.new(Store.new(files)).load_game()
	_check(restarted.accepted and restarted.snapshot == harvested.snapshot, "restart reloads exact snapshot")


func _test_rules_and_revision_guards() -> void:
	var context := _new_context()
	var service: Service = context.service
	var before := service.get_snapshot()
	var stale := _request(service, "till_tile", TILE)
	stale.expected_revision = before.state_revision + 1
	var stale_result := service.submit_action(stale)
	_check(stale_result.error_code == "STALE_REVISION", "stale revision rejected")
	_check(service.get_snapshot() == before, "stale revision has no mutation")
	var duplicate := _request(service, "till_tile", TILE)
	var first := service.submit_action(duplicate)
	_check(first.accepted, "first fixed action accepted")
	duplicate.expected_revision = service.get_snapshot().state_revision
	var duplicate_result := service.submit_action(duplicate)
	_check(duplicate_result.error_code == "DUPLICATE_ACTION", "duplicate action rejected")
	_check(service.get_snapshot().state_revision == 1, "duplicate action does not increment revision")
	var missing_version_before := service.get_snapshot()
	var missing_version := _request(service, "till_tile", {"tile_id": "r0c1"})
	missing_version.erase("protocol_version")
	var missing_version_result := service.submit_action(missing_version)
	_check(missing_version_result.error_code == "INVALID_ACTION", "missing action protocol version rejected")
	_check(service.get_snapshot() == missing_version_before, "missing action protocol version has no mutation")
	_reject(service, "till_tile", {"tile_id": "r2c2"}, "TILE_LOCKED", "locked tile action")
	_reject(service, "plant_radish", {"tile_id": "r0c1"}, "TILE_NOT_TILLED", "plant before till")
	_reject(service, "advance_day", {"amount": 2}, "INVALID_QUANTITY", "advance more than one day")
	_reject(service, "buy_seed", {"item_id": "radish", "quantity": 1}, "INVALID_ITEM", "buy produce as seed")
	_reject(service, "fulfill_order", {"order_id": "other"}, "INVALID_ORDER", "unknown order")
	_reject(service, "purchase_expansion", {"expansion_id": "other"}, "INVALID_EXPANSION", "unknown expansion")


func _test_quantity_and_failure_rollback() -> void:
	var context := _new_context()
	var service: Service = context.service
	for quantity in [0, -1, 100, 1.5, "1", true]:
		_reject(service, "buy_seed", {"item_id": "seed_radish", "quantity": quantity}, "INVALID_QUANTITY", "invalid buy quantity " + str(quantity))
	var files: Memory = context.files
	files.failure = "write_temporary"
	_reject(service, "till_tile", TILE, "SAVE_WRITE_FAILED", "temporary write failure rollback")
	files.failure = ""
	_accept(service, "till_tile", TILE, "retry after cleared write failure")


func _test_order_route() -> void:
	var context := _new_context()
	var service: Service = context.service
	_grow_six(service, true)
	_accept(service, "fulfill_order", ORDER, "fulfill fixed order")
	_reject(service, "fulfill_order", ORDER, "ORDER_ALREADY_SETTLED", "repeat fixed order")
	_reject(service, "sell_produce", {"item_id": "radish", "quantity": 6}, "INSUFFICIENT_INVENTORY", "reuse ordered produce")
	_accept(service, "sell_produce", {"item_id": "radish", "quantity": 3}, "sell remaining three")
	_check(service.get_snapshot().economy.gold == 33, "order route first balance is 33")
	_accept(service, "buy_seed", SIX_SEEDS, "buy six seeds order route")
	_check(service.get_snapshot().economy.gold == 21, "order route replant balance is 21")
	_grow_six(service, false)
	_accept(service, "sell_produce", {"item_id": "radish", "quantity": 6}, "sell second crop order route")
	_check(service.get_snapshot().economy.gold == 51, "order route second balance is 51")
	_accept(service, "purchase_expansion", EXPANSION, "purchase expansion order route")
	var expanded := service.get_snapshot()
	_check(expanded.economy.gold == 15, "order route expansion balance is 15")
	_check(expanded.economy.items.seed_radish == 3, "expansion grants three seeds")
	_check(expanded.farm.tiles[6].unlocked and expanded.farm.tiles[8].unlocked, "expansion unlocks third row")
	_reject(service, "purchase_expansion", EXPANSION, "EXPANSION_ALREADY_PURCHASED", "repeat expansion")


func _test_direct_sale_route() -> void:
	var context := _new_context()
	var service: Service = context.service
	_grow_six(service, true)
	_accept(service, "sell_produce", {"item_id": "radish", "quantity": 6}, "sell first direct route crop")
	_check(service.get_snapshot().economy.gold == 30, "direct route first balance is 30")
	_accept(service, "buy_seed", SIX_SEEDS, "buy six seeds direct route")
	_check(service.get_snapshot().economy.gold == 18, "direct route replant balance is 18")
	_grow_six(service, false)
	_accept(service, "sell_produce", {"item_id": "radish", "quantity": 6}, "sell second direct route crop")
	_check(service.get_snapshot().economy.gold == 48, "direct route second balance is 48")
	_accept(service, "purchase_expansion", EXPANSION, "purchase expansion direct route")
	_check(service.get_snapshot().economy.gold == 12, "direct route expansion balance is 12")


func _test_future_version_and_temporary_recovery() -> void:
	var initial_text := FileAccess.get_file_as_string("res://tests/fixtures/state/initial_v1.json")
	var future_files := Memory.new()
	future_files.slots[Memory.MAIN] = initial_text.replace('"save_version": 1', '"save_version": 2')
	var future_service := Service.new(Store.new(future_files))
	var future_result := future_service.start()
	_check(future_result.error_code == "SAVE_INCOMPATIBLE", "future save version is rejected")
	_check(future_result.get("write_blocked", false), "future save version blocks writes")
	_check(future_service.get_snapshot().is_empty(), "future save does not create a new game")

	var temporary_files := Memory.new()
	temporary_files.slots[Memory.MAIN] = "{"
	temporary_files.slots[Memory.BAK] = "[]"
	temporary_files.slots[Memory.TMP] = initial_text
	var temporary_service := Service.new(Store.new(temporary_files))
	var temporary_result := temporary_service.start()
	_check(temporary_result.status == "temporary_available", "valid temporary is offered, not auto-loaded")
	_check(not temporary_result.accepted, "temporary recovery requires consent")
	var slots_before := temporary_files.slots.duplicate(true)
	var wrong := temporary_service.confirm_temporary_recovery("wrong-checksum")
	_check(not wrong.accepted and temporary_files.slots == slots_before, "wrong temporary confirmation preserves files")
	var confirmed := temporary_service.confirm_temporary_recovery(temporary_result.temporary_checksum)
	_check(confirmed.accepted and confirmed.status == "recovered_temporary", "confirmed temporary recovers")


# Client/input/viewport checks intentionally live in run_client_contract.gd. They are skipped
# until TASK-004 provides Main.tscn and the documented injection methods.
