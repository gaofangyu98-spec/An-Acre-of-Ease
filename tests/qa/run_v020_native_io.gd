extends SceneTree
## TASK-023-V020-QA-MILESTONE native Windows I/O.
## Run from an isolated v0.2 project with APPDATA/LOCALAPPDATA/TEMP redirected.
## This script only uses the isolated user:// path and never reads a player save.

const Service := preload("res://game/scripts/state/state_service.gd")
const Store := preload("res://game/scripts/state/save_store.gd")
const Files := preload("res://game/scripts/state/save_files.gd")
const Codec := preload("res://game/scripts/state/save_codec.gd")
const ROOT_FIELDS := ["schema_id", "save_version", "save_id", "state_revision", "time", "weather", "economy", "farm", "orders", "recent_action_ids", "checksum"]
const TILE := {"tile_id": "r0c0"}

var _checks := 0
var _failures := 0
var _next_id := 1
var _files: Files


func _initialize() -> void:
	_files = Files.new()
	_check(OS.get_name() == "Windows", "Windows target")
	_check(_files.safe_paths(), "safe isolated user path")
	_check(ProjectSettings.get_setting("application/config/name", "") == Files.APP, "v0.2 production app name")
	_test_first_write_rotation_restart()
	_test_bad_primary_recovery()
	_test_tmp_candidate_and_lock_shape()
	print("TASK-023-V020-NATIVE-IO checks=%d failures=%d" % [_checks, _failures])
	quit(0 if _failures == 0 else 1)


func _check(ok: bool, label: String) -> void:
	_checks += 1
	if not ok:
		_failures += 1
		push_error("TASK-023-V020-NATIVE-IO: " + label)


func _new_id() -> String:
	var id := "40000000-0000-4000-8000-%012d" % _next_id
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


func _submit(service: Service, kind: String, payload: Dictionary) -> Dictionary:
	return service.submit_action(_request(service, kind, payload))


func _new_service() -> Service:
	return Service.new(Store.new(Files.new()))


func _read_slot(path: String) -> Dictionary:
	return _files.read_slot(path)


func _bytes(path: String) -> PackedByteArray:
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null:
		return PackedByteArray()
	var data := file.get_buffer(file.get_length())
	file.close()
	return data


func _write_raw(path: String, text: String) -> bool:
	var file := FileAccess.open(path, FileAccess.WRITE)
	if file == null:
		return false
	var ok := file.store_string(text)
	file.flush()
	ok = ok and file.get_error() == OK
	file.close()
	return ok and FileAccess.get_file_as_string(path) == text


func _valid_v1(state: Dictionary) -> bool:
	if state.size() != ROOT_FIELDS.size() or not state.has_all(ROOT_FIELDS):
		return false
	return state.save_version == 1 and state.checksum == Codec.checksum(state)


func _test_first_write_rotation_restart() -> void:
	var service := _new_service()
	var started := service.start()
	_check(started.accepted and started.status == "saved", "first start saves new v1")
	_check(started.snapshot.state_revision == 0 and _valid_v1(started.snapshot), "first state is v1 revision zero")
	_check(_read_slot(Files.MAIN).status == "valid", "main slot valid after first save")
	_check(_read_slot(Files.TMP).status == "valid", "tmp slot valid after first save")
	_check(_read_slot(Files.BAK).status == "missing", "backup absent before first mutation")
	_check(FileAccess.file_exists(Files.LOCK) and FileAccess.get_file_as_string(Files.LOCK).is_empty(), "empty lock file exists")
	var before_main := _bytes(Files.MAIN)
	var changed := _submit(service, "till_tile", TILE)
	_check(changed.accepted and changed.status == "saved", "first action saves")
	_check(changed.state_revision == 1 and _valid_v1(changed.snapshot), "first action revision one/v1")
	_check(_read_slot(Files.MAIN).state.state_revision == 1, "main is newest revision")
	_check(_read_slot(Files.BAK).status == "valid" and _read_slot(Files.BAK).state.state_revision == 0, "backup is prior revision")
	_check(_read_slot(Files.TMP).state.state_revision == 1, "temporary retains candidate")
	_check(_bytes(Files.BAK) == before_main, "backup preserves previous bytes exactly")
	var restart := _new_service().load_game()
	_check(restart.accepted and restart.snapshot == changed.snapshot, "restart reads exact snapshot")
	var main_bytes := _bytes(Files.MAIN)
	var restart_again := _new_service().load_game()
	_check(restart_again.accepted and _bytes(Files.MAIN) == main_bytes, "restart leaves main bytes unchanged")
	_check(restart_again.snapshot.keys().size() == 11, "restart keeps 11 root fields")


func _test_bad_primary_recovery() -> void:
	_check(_write_raw(Files.MAIN, "{"), "inject corrupt primary")
	var service := _new_service()
	var recovered := service.load_game()
	_check(recovered.accepted and recovered.status == "recovered_backup", "corrupt primary recovers backup")
	_check(recovered.snapshot.state_revision == 0 and _valid_v1(recovered.snapshot), "backup recovery restores prior v1")
	var repaired := _submit(service, "till_tile", TILE)
	_check(repaired.accepted and repaired.state_revision == 1, "recovered service can commit")
	_check(_read_slot(Files.MAIN).status == "valid" and _read_slot(Files.BAK).status == "valid", "recovery rewrites valid slots")
	var exact := _bytes(Files.MAIN)
	var restarted := _new_service().load_game()
	_check(restarted.accepted and restarted.snapshot.state_revision == 1, "post-recovery restart succeeds")
	_check(_bytes(Files.MAIN) == exact, "post-recovery restart preserves bytes")


func _test_tmp_candidate_and_lock_shape() -> void:
	var initial_text := FileAccess.get_file_as_string("res://tests/fixtures/state/initial_v1.json")
	_check(not initial_text.is_empty(), "fixture readable for tmp candidate")
	_check(_write_raw(Files.MAIN, "{"), "reinject corrupt primary for tmp test")
	_check(_write_raw(Files.BAK, "[]"), "inject corrupt backup for tmp test")
	_check(_write_raw(Files.TMP, initial_text), "inject valid temporary candidate")
	var service := _new_service()
	var offered := service.load_game()
	_check(offered.status == "temporary_available" and not offered.accepted, "valid tmp requires explicit consent")
	_check(not offered.temporary_checksum.is_empty(), "tmp recovery exposes checksum")
	var confirmed := service.confirm_temporary_recovery(offered.temporary_checksum)
	_check(confirmed.accepted and confirmed.status == "recovered_temporary", "confirmed tmp recovery succeeds")
	_check(_valid_v1(confirmed.snapshot) and confirmed.snapshot.state_revision == 0, "tmp recovery keeps v1 roots")
	_check(FileAccess.file_exists(Files.LOCK) and FileAccess.get_file_as_string(Files.LOCK).is_empty(), "lock remains empty after recovery")
