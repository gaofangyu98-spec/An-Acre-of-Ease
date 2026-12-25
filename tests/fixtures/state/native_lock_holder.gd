extends SceneTree
## Cross-process lock holder for TASK-003-NATIVE-IO. It only opens the fixed
## empty lock handle and never reads or writes a save slot.

const Files := preload("res://game/scripts/state/save_files.gd")
func _initialize() -> void:
	var files := Files.new()
	if not files.safe_paths():
		quit(2)
		return
	var lock := FileAccess.open(Files.LOCK, FileAccess.WRITE_READ)
	if lock == null:
		quit(3)
		return
	var marker_path := OS.get_environment("YMX_LOCK_MARKER")
	var marker := FileAccess.open(marker_path, FileAccess.WRITE)
	if marker == null or not marker.store_string("ready"):
		quit(4)
		return
	marker.close()
	OS.delay_msec(1500)
	lock.close()
	# The marker is intentionally left in the isolated test directory; no runtime
	# deletion is used. The parent checks its content, not mere existence.
	quit(0)
