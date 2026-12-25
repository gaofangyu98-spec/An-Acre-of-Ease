extends RefCounted
## Client entry point. Use one instance, serialize calls and lock UI while a request is pending.
## start() loads or creates ONLY when all slots are absent. A recovery prompt must pass back
## temporary_checksum to confirm_temporary_recovery() after explicit user consent.

const Rules := preload("res://game/data/farm_rules.gd")
const State := preload("res://game/scripts/state/game_state.gd")
const Actions := preload("res://game/scripts/state/state_actions.gd")
const Store := preload("res://game/scripts/state/save_store.gd")

var _store: Store
var _state: Dictionary = {}
var _pending_checksum := ""
var _write_blocked := false
var _block_code := ""


func _init(store: Store = null) -> void:
	_store = store if store != null else Store.new()


func get_snapshot() -> Dictionary:
	return _state.duplicate(true)


func get_rules() -> Dictionary:
	return Rules.snapshot()


func new_action_id() -> String:
	return State.uuid()


func start() -> Dictionary:
	var result := load_game()
	return new_game() if result.status == "empty" and _state.is_empty() else result


func new_game() -> Dictionary:
	if _write_blocked:
		return _result(false, null, _block_error(), "write_blocked")
	if not _state.is_empty():
		return _result(false, null, "INVALID_STATE", "already_loaded")
	return _finish(_store.commit(State.initial(), {}))


func load_game() -> Dictionary:
	var io := _store.load_slot()
	var result := _finish(io)
	# A fresh, verified read is the only operation that can clear a protection
	# latch. Ordinary rejected actions and failed saves never unlock writes.
	if io.error_code == null and not io.get("write_blocked", false) and not io.state.is_empty():
		_write_blocked = false
		_block_code = ""
		result.write_blocked = false
	return result


func confirm_temporary_recovery(temporary_checksum: String) -> Dictionary:
	if _pending_checksum.is_empty() or temporary_checksum != _pending_checksum:
		return _result(false, null, "INVALID_ACTION", "confirmation_required")
	_pending_checksum = ""
	var io := _store.load_slot(temporary_checksum)
	var result := _finish(io)
	if io.error_code == null and not io.get("write_blocked", false) and not io.state.is_empty():
		_write_blocked = false
		_block_code = ""
		result.write_blocked = false
	return result


func save_game() -> Dictionary:
	if _state.is_empty():
		return _result(false, null, "INVALID_STATE", "not_loaded")
	if _write_blocked:
		return _result(false, null, _block_error(), "write_blocked")
	return _finish(_store.commit(get_snapshot(), _state))


func submit_action(request: Variant) -> Dictionary:
	var action_id: Variant = null
	if request is Dictionary and request.get("action_id") is String:
		action_id = request.action_id
	if _state.is_empty():
		return _result(false, action_id, "INVALID_STATE", "not_loaded")
	if _write_blocked:
		return _result(false, action_id, _block_error(), "write_blocked")
	var error := Actions.check_request(_state, request)
	if not error.is_empty():
		return _result(false, action_id, error, "rejected")
	var candidate := get_snapshot()
	error = Actions.apply(candidate, request)
	if not error.is_empty():
		return _result(false, action_id, error, "rejected")
	return _finish(_store.commit(candidate, _state), action_id)


func _finish(io: Dictionary, action_id: Variant = null) -> Dictionary:
	var accepted: bool = io.error_code == null and not io.state.is_empty()
	if accepted:
		# This is the only assignment to live data, always from a verified disk read.
		_state = io.state
	var blocked: bool = io.get("write_blocked", false) or io.error_code == "SAVE_INCOMPATIBLE"
	if blocked:
		_write_blocked = true
		_block_code = io.get("block_code", io.error_code)
	_pending_checksum = io.get("temporary_checksum", "")
	var result := _result(accepted, action_id, io.error_code, io.status)
	result.checks = io.get("checks", {}).duplicate(true)
	result.write_blocked = _write_blocked
	if not _pending_checksum.is_empty():
		result.temporary_checksum = _pending_checksum
	return result


func _block_error() -> String:
	return _block_code if not _block_code.is_empty() else "SAVE_WRITE_FAILED"


func _result(accepted: bool, id: Variant, code: Variant, status: String) -> Dictionary:
	return {
		"accepted": accepted, "action_id": id, "state_revision": _state.get("state_revision"),
		"error_code": code, "status": status, "snapshot": get_snapshot(),
		"write_blocked": _write_blocked,
	}
