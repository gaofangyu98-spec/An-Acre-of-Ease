extends SceneTree
## TASK-003-NATIVE-IO / v0.1.0.
## Runs only in a fresh whitelisted project with APPDATA redirected to the
## YiMuXian_QA_AppData root. It never touches the production user directory.

const Service := preload("res://game/scripts/state/state_service.gd")
const Store := preload("res://game/scripts/state/save_store.gd")
const Files := preload("res://game/scripts/state/save_files.gd")
const Codec := preload("res://game/scripts/state/save_codec.gd")

const TILE := {"tile_id": "r0c0"}
const TIMEOUT_MS := 8_000

var _checks := 0
var _failures := 0
var _started_at := 0
var _files: Files
var _marker := ""


func _initialize() -> void:
	_started_at = Time.get_ticks_msec()
	_files = Files.new()
	_check(OS.get_name() == "Windows", "Windows target")
	_check(ProjectSettings.get_setting("application/config/name", "") == Files.QA_APP, "isolated app name")
	_check(files_safe(), "safe isolated user path")
	_marker = "user://native_lock_ready_%s.marker" % str(OS.get_process_id())
	_write_raw(_marker, "pending")
	_test_first_write_and_rotation()
	_test_bad_primary_recovery()
	_test_lock_conflict_and_reentry()
	print("TASK-003-NATIVE-IO checks=%d failures=%d elapsed_ms=%d" % [
		_checks, _failures, Time.get_ticks_msec() - _started_at,
	])
	quit(0 if _failures == 0 else 1)


func _check(ok: bool, label: String) -> void:
	_checks += 1
	if not ok:
		_failures += 1
		push_error("TASK-003-NATIVE-IO: " + label)


func files_safe() -> bool:
	return _files.safe_paths()


func _new_service() -> Service:
	return Service.new(Store.new(Files.new()))


func _request(service: Service, kind: String, payload: Dictionary) -> Dictionary:
	var snapshot := service.get_snapshot()
	return {
		"protocol_version": 1,
		"action_id": service.new_action_id(),
		"type": kind,
		"expected_revision": snapshot.get("state_revision"),
		"payload": payload,
	}


func _submit(service: Service, kind: String, payload: Dictionary) -> Dictionary:
	return service.submit_action(_request(service, kind, payload))


func _read(path: String) -> Dictionary:
	return Codec.decode(FileAccess.get_file_as_string(path))


func _file_size(path: String) -> int:
	return FileAccess.get_size(path)


func _test_first_write_and_rotation() -> void:
	var service := _new_service()
	var started := service.start()
	_check(started.accepted and started.status == "saved", "first write accepted")
	_check(started.snapshot.state_revision == 0, "first revision zero")
	_check(_files.read_slot(Files.MAIN).status == "valid", "first main valid")
	_check(_files.read_slot(Files.TMP).status == "valid", "first tmp valid")
	_check(_files.read_slot(Files.BAK).status == "missing", "first backup absent")
	_check(FileAccess.file_exists(Files.LOCK) and _file_size(Files.LOCK) == 0, "empty lock remains")

	var changed := _submit(service, "till_tile", TILE)
	_check(changed.accepted and changed.status == "saved", "rotation accepted")
	_check(changed.snapshot.state_revision == 1, "rotation revision one")
	var main := _files.read_slot(Files.MAIN)
	var backup := _files.read_slot(Files.BAK)
	var temporary := _files.read_slot(Files.TMP)
	_check(main.status == "valid" and main.state.state_revision == 1, "rotated main valid")
	_check(backup.status == "valid" and backup.state.state_revision == 0, "rotated backup previous")
	_check(temporary.status == "valid" and temporary.state.state_revision == 1, "candidate retained")
	var restarted := _new_service().load_game()
	_check(restarted.accepted and restarted.snapshot.state_revision == 1, "restart after rotation")


func _write_raw(path: String, text: String) -> bool:
	var file := FileAccess.open(path, FileAccess.WRITE)
	if file == null:
		return false
	var ok := file.store_string(text)
	file.flush()
	ok = ok and file.get_error() == OK
	file.close()
	return ok and FileAccess.get_file_as_string(path) == text


func _test_bad_primary_recovery() -> void:
	_check(_write_raw(Files.MAIN, "{"), "inject corrupt primary")
	var recovered_service := _new_service()
	var recovered := recovered_service.load_game()
	_check(recovered.accepted and recovered.status == "recovered_backup", "backup recovery accepted")
	_check(recovered.snapshot.state_revision == 0, "backup recovery keeps prior revision")
	var repaired := _submit(recovered_service, "till_tile", TILE)
	_check(repaired.accepted and repaired.status == "saved", "repair from backup accepted")
	var repaired_main := _files.read_slot(Files.MAIN)
	var preserved_backup := _files.read_slot(Files.BAK)
	_check(repaired_main.status == "valid" and repaired_main.state.state_revision == 1, "repair main valid")
	_check(preserved_backup.status == "valid" and preserved_backup.state.state_revision == 0, "valid backup preserved")
	var restart := _new_service().load_game()
	_check(restart.accepted and restart.snapshot.state_revision == 1, "restart after primary recovery")


func _test_lock_conflict_and_reentry() -> void:
	OS.set_environment("YMX_LOCK_MARKER", ProjectSettings.globalize_path(_marker))
	var holder := OS.create_process(OS.get_executable_path(), PackedStringArray([
		"--headless", "--path", ProjectSettings.globalize_path("res://"),
		"--script", "res://tests/fixtures/state/native_lock_holder.gd",
	]))
	_check(holder > 0, "lock holder process created")
	var deadline := Time.get_ticks_msec() + TIMEOUT_MS
	while FileAccess.get_file_as_string(_marker) != "ready" and Time.get_ticks_msec() < deadline:
		if holder > 0 and not OS.is_process_running(holder):
			break
		OS.delay_msec(10)
	_check(FileAccess.get_file_as_string(_marker) == "ready", "lock holder acquired")

	var service := _new_service()
	var loaded := service.load_game()
	_check(loaded.accepted and loaded.snapshot.state_revision == 1, "load before lock conflict")
	var blocked := _submit(service, "till_tile", {"tile_id": "r0c1"})
	_check(not blocked.accepted and blocked.error_code == "SAVE_WRITE_FAILED", "lock conflict rejected")
	_check(blocked.status == "lock_busy", "lock conflict diagnostic")
	_check(service.get_snapshot().state_revision == 1, "lock conflict no mutation")

	deadline = Time.get_ticks_msec() + TIMEOUT_MS
	while holder > 0 and OS.is_process_running(holder) and Time.get_ticks_msec() < deadline:
		OS.delay_msec(10)
	var holder_code := OS.get_process_exit_code(holder) if holder > 0 else -1
	_check(holder_code == 0, "lock holder released cleanly")
	var retried := _submit(service, "till_tile", {"tile_id": "r0c1"})
	_check(retried.accepted and retried.snapshot.state_revision == 2, "reentry after release")
	var restarted := _new_service().load_game()
	_check(restarted.accepted and restarted.snapshot.state_revision == 2, "restart after lock reentry")
