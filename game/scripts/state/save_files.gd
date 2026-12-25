extends RefCounted
## Windows-native save adapter for v1.
## FileAccess.WRITE uses Godot 4.8's same-directory safe save-and-swap path;
## savegame.lock is held as an open handle and is never treated as a sentinel.

const Codec := preload("res://game/scripts/state/save_codec.gd")
const MAIN := "user://savegame.json"
const BAK := "user://savegame.bak"
const TMP := "user://savegame.tmp"
const LOCK := "user://savegame.lock"
const FILES := [MAIN, BAK, TMP]
const SAVE_FILES := [MAIN, BAK, TMP]
const ALL_FILES := [MAIN, BAK, TMP, LOCK]
const SAVE_LIMIT := 1_048_576
const APP := "一亩闲"
const QA_APP := "一亩闲_QA"
const QA_ROOT := "YiMuXian_QA_AppData"

# The open lock handle covers re-read, staging, publish and post-publish readback.
# It is intentionally a fixed, empty file. A leftover file is harmless: only the
# open WRITE_READ handle decides whether another process can enter.
var _lock: FileAccess
var _transaction_started := false


func _init() -> void:
	# This is process-global in Godot. It is enabled once before any production
	# FileAccess.WRITE so close() performs ReplaceFileW/MoveFileW on Windows.
	OS.set_use_file_access_save_and_swap(true)


func safe_paths() -> bool:
	if OS.get_name() != "Windows":
		return false
	var name: String = ProjectSettings.get_setting("application/config/name", "")
	var appdata := OS.get_environment("APPDATA").replace("\\", "/").simplify_path()
	var root := OS.get_user_data_dir().replace("\\", "/").simplify_path()
	if name not in [APP, QA_APP] or appdata.is_empty() or not _local_drive(root):
		return false
	# QA must run under an explicitly isolated APPDATA root. Production uses the
	# normal per-user Godot root and never accepts the QA path.
	if name == QA_APP and appdata.get_file() != QA_ROOT:
		return false
	if name == APP and appdata.get_file() == QA_ROOT:
		return false
	if not _is_safe_existing_path(appdata):
		return false
	var godot_dir := appdata.path_join("Godot")
	var userdata_parent := godot_dir.path_join("app_userdata")
	if not _ensure_child_dir(appdata, godot_dir) or not _ensure_child_dir(godot_dir, userdata_parent):
		return false
	var expected := userdata_parent.path_join(name)
	if root != expected:
		return false
	if not _ensure_child_dir(userdata_parent, root) or not _is_safe_existing_path(root):
		return false
	for path: String in ALL_FILES:
		var full := ProjectSettings.globalize_path(path).replace("\\", "/").simplify_path()
		if full != root.path_join(path.get_file()) or not _local_drive(full):
			return false
		if _is_reparse(full):
			return false
	return true


func read_slot(path: String) -> Dictionary:
	if path not in FILES:
		return Codec.record("unreadable", "path")
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null:
		if FileAccess.get_open_error() == ERR_FILE_NOT_FOUND and not FileAccess.file_exists(path):
			return Codec.record("missing", "absent")
		return Codec.record("unreadable", "open")
	var size := file.get_length()
	if file.get_error() != OK or size < 0 or size > SAVE_LIMIT:
		file.close()
		return Codec.record("unreadable", "size")
	if size == 0:
		file.close()
		return Codec.record("corrupt", "empty")
	var bytes := file.get_buffer(size)
	var complete := bytes.size() == size and file.get_error() == OK and file.get_length() == size
	file.close()
	if not complete:
		return Codec.record("unreadable", "read")
	var text := bytes.get_string_from_utf8()
	if bytes != text.to_utf8_buffer():
		return Codec.record("corrupt", "encoding")
	return Codec.decode(text)


func writer_pending() -> bool:
	return _transaction_started and (_lock == null or not _lock.is_open())


func begin_write() -> Dictionary:
	if _transaction_started or not safe_paths():
		return {"step": "unsafe_path_or_busy", "exit_code": -1}
	var lock := FileAccess.open(LOCK, FileAccess.WRITE_READ)
	if lock == null:
		# A second process gets a sharing violation here. Do not inspect or write
		# any save slot before the handle is acquired.
		return {"step": "lock_busy", "exit_code": FileAccess.get_open_error()}
	_lock = lock
	_transaction_started = true
	return {}


func write_tmp(text: String) -> bool:
	if not _lock_is_open() or not safe_paths():
		return false
	return _write_swapped(TMP, text)


func publish(has_main: bool, rotate: bool = false) -> Dictionary:
	if not _lock_is_open() or not safe_paths():
		return {"step": "writer_lost", "exit_code": -1}
	var staged := read_slot(TMP)
	if staged.status != "valid":
		return {"step": "temporary_missing", "exit_code": -1}
	var candidate_text := FileAccess.get_file_as_string(TMP)
	if candidate_text.is_empty():
		return {"step": "temporary_read", "exit_code": -1}
	var before_main := read_slot(MAIN)
	# Only a verified, valid old main may be copied to .bak. A corrupt main is
	# never rotated over a valid backup during recovery.
	if rotate:
		if before_main.status != "valid":
			return {"step": "primary_not_valid", "exit_code": -1}
		var previous_text := FileAccess.get_file_as_string(MAIN)
		if previous_text.is_empty() or not _write_swapped(BAK, previous_text):
			return {"step": "backup_write", "exit_code": -1}
		var backup := read_slot(BAK)
		if backup.status != "valid" or backup.state.checksum != before_main.state.checksum:
			return {"step": "backup_verify", "exit_code": -1}
	# The final publish is itself a native safe swap. A missing or corrupt primary
	# is replaced without touching a valid .bak; an existing valid primary was
	# already copied to .bak above.
	if not _write_swapped(MAIN, candidate_text):
		return {"step": "primary_write", "exit_code": -1}
	return {"step": "native_save_and_swap", "exit_code": 0, "rotate": rotate}


func end_write() -> void:
	if _lock != null:
		_lock.close()
	_lock = null
	_transaction_started = false


func _write_swapped(path: String, text: String) -> bool:
	if path not in FILES or text.is_empty():
		return false
	var file := FileAccess.open(path, FileAccess.WRITE)
	if file == null:
		return false
	var ok := file.store_string(text)
	file.flush()
	ok = ok and file.get_error() == OK
	file.close()
	if not ok or not FileAccess.file_exists(path):
		return false
	# FileAccess.close() has no result. Readback is the commit evidence.
	return FileAccess.get_file_as_string(path) == text


func _lock_is_open() -> bool:
	return _lock != null and _lock.is_open()


func _is_safe_existing_path(path: String) -> bool:
	var parent := path.get_base_dir()
	var directory := DirAccess.open(parent)
	return directory != null and directory.dir_exists(path) and not directory.is_link(path)


func _ensure_child_dir(parent: String, child: String) -> bool:
	parent = parent.replace("\\", "/").simplify_path()
	child = child.replace("\\", "/").simplify_path()
	if child.get_base_dir() != parent:
		return false
	var directory := DirAccess.open(parent)
	if directory == null or directory.is_link(child):
		return false
	if directory.dir_exists(child):
		return true
	return directory.make_dir(child) == OK and directory.dir_exists(child) and not directory.is_link(child)


func _is_reparse(path: String) -> bool:
	var directory := DirAccess.open(path.get_base_dir())
	return directory != null and directory.is_link(path)


func _local_drive(path: String) -> bool:
	return (
		path.length() >= 3 and path[0].to_lower() in "abcdefghijklmnopqrstuvwxyz"
		and path.substr(1, 2) == ":/" and path.find(":", 2) == -1
	)
