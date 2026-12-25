extends "res://game/scripts/state/save_files.gd"
## Test double. Every public I/O operation is overridden; no process or player files.

var slots := {}
var failure := ""
var publishes := 0
var locked := false


func safe_paths() -> bool:
	return failure != "unsafe_path"


func begin_write() -> Dictionary:
	if failure == "lock_busy":
		return {"step": "lock_busy", "exit_code": ERR_FILE_CANT_OPEN}
	if failure == "unsafe_path":
		return {"step": "unsafe_path", "exit_code": -1}
	locked = true
	return {}


func writer_pending() -> bool:
	return failure == "commit_uncertain"


func end_write() -> void:
	locked = false


func read_slot(path: String) -> Dictionary:
	if failure == "unreadable_slot" and path == MAIN:
		return Codec.record("unreadable", "injected")
	if not slots.has(path):
		return Codec.record("missing", "absent")
	return Codec.decode(slots[path])


func write_tmp(text: String) -> bool:
	if not locked or failure == "write_temporary":
		return false
	slots[TMP] = "{" if failure == "verify_temporary" else text
	return true


func publish(has_main: bool, rotate: bool = false) -> Dictionary:
	publishes += 1
	if failure == "commit_uncertain":
		return {"step": "commit_uncertain", "exit_code": -1, "pending": true}
	if failure in ["native_save_and_swap", "file_replace", "timeout", "launch_failed"]:
		return {"step": failure, "exit_code": 20 if failure == "file_replace" else -1}
	if rotate:
		if failure == "verify_backup":
			return {"step": "verify_backup", "exit_code": -1}
		slots[BAK] = slots[MAIN]
	if failure == "verify_primary":
		slots[MAIN] = slots[TMP]
		return {"step": "verify_primary", "exit_code": 20}
	if failure == "post_verify_backup":
		slots[MAIN] = slots[TMP]
		slots[BAK] = "{"
		return {"step": "post_verify_backup", "exit_code": 20}
	slots[MAIN] = slots[TMP]
	# The fixed candidate remains available for manual inspection/recovery.
	return {"step": "test_native_publish", "exit_code": 0}
