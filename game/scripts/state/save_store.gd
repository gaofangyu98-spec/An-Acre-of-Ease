extends RefCounted
## v1 transaction coordinator. Only SaveFiles touches the OS. A process result is
## diagnostic, not the commit point: always reconcile against the verified primary.

const Files := preload("res://game/scripts/state/save_files.gd")
const Codec := preload("res://game/scripts/state/save_codec.gd")
const State := preload("res://game/scripts/state/game_state.gd")

static var _gate := Mutex.new()
var _files: Files


func _init(files: Files = null) -> void:
	_files = files if files != null else Files.new()


func load_slot(confirmed_checksum: String = "") -> Dictionary:
	_gate.lock()
	var disk := _inspect()
	if disk.status == "temporary_available" and disk.temporary_checksum == confirmed_checksum:
		disk = _transact({}, {}, confirmed_checksum)
		if disk.error_code == null and not disk.state.is_empty():
			# The user explicitly accepted the candidate. Keep the recovery event
			# distinct even when the write is degraded and therefore write-blocked.
			disk.status = "recovered_temporary"
	_gate.unlock()
	return disk


func commit(candidate: Dictionary, previous: Dictionary) -> Dictionary:
	if not State.valid(candidate):
		return _failure("INVALID_STATE", "validation")
	candidate.checksum = Codec.checksum(candidate)
	_gate.lock()
	var disk := _inspect()
	var result := _preflight(disk, candidate, previous)
	if result.is_empty():
		result = _transact(candidate, previous, "")
	_gate.unlock()
	return result


# Empty result means a state change is still required. A checkpoint never rotates files.
func _preflight(disk: Dictionary, candidate: Dictionary, previous: Dictionary) -> Dictionary:
	if disk.error_code != null:
		return disk
	if disk.write_blocked:
		return _failure(disk.block_code, "protected_slot", disk.checks)
	if previous.is_empty():
		if disk.status != "empty" or candidate.state_revision != 0:
			return _failure("INVALID_STATE", "existing_save", disk.checks)
		return {}
	if disk.state.get("checksum") != previous.checksum:
		return _failure("SAVE_WRITE_FAILED", "disk_changed", disk.checks)
	if candidate.checksum == previous.checksum:
		if disk.status == "loaded":
			disk.status = "verified"
		return disk
	return {}


# Acquire the Windows writer lease BEFORE touching shared .tmp. Re-read all three
# slots under the lease, so another instance cannot settle an old revision twice.
func _transact(candidate: Dictionary, previous: Dictionary, confirmation: String) -> Dictionary:
	var problem := _files.begin_write()
	if not problem.is_empty():
		return _failure("SAVE_WRITE_FAILED", problem.step, problem)
	var result := _under_lease(candidate, previous, confirmation)
	_files.end_write()
	return result


func _under_lease(candidate: Dictionary, previous: Dictionary, confirmation: String) -> Dictionary:
	var disk := _inspect()
	if confirmation.is_empty():
		var issue := _preflight(disk, candidate, previous)
		if not issue.is_empty():
			return issue
		if not _files.safe_paths() or not _files.write_tmp(Codec.encode(candidate)):
			return _failure("SAVE_WRITE_FAILED", "write_temporary")
	else:
		if disk.status != "temporary_available" or disk.temporary_checksum != confirmation:
			if disk.error_code == "SAVE_INCOMPATIBLE" or disk.write_blocked:
				return _failure(disk.block_code, "protected_slot", disk.checks)
			return _failure("SAVE_CORRUPT", "temporary_changed", disk.checks)
	var expected: String = candidate.checksum if confirmation.is_empty() else confirmation
	var staged := _files.read_slot(Files.TMP)
	if staged.status == "incompatible":
		return _failure("SAVE_INCOMPATIBLE", "future_temporary")
	if staged.status != "valid" or staged.state.checksum != expected:
		return _failure("SAVE_WRITE_FAILED", "verify_temporary", {"temporary": staged.reason})
	return _publish(staged.state, disk, previous.get("checksum", ""))


func _inspect() -> Dictionary:
	if _files.writer_pending():
		return _failure("SAVE_WRITE_FAILED", "commit_uncertain", {"pending": true})
	if not _files.safe_paths():
		return _failure("SAVE_WRITE_FAILED", "unsafe_path")
	var main := _files.read_slot(Files.MAIN)
	var backup := _files.read_slot(Files.BAK)
	var temp := _files.read_slot(Files.TMP)
	var checks := {"main": main.reason, "backup": backup.reason, "temporary": temp.reason}
	var slots := [main.status, backup.status, temp.status]
	var result := {
		"error_code": null, "status": "empty", "state": {}, "checks": checks,
		"main_status": main.status, "backup_status": backup.status,
		"write_blocked": false, "block_code": "",
	}
	if main.status == "incompatible":
		return _failure("SAVE_INCOMPATIBLE", "future_main", checks)
	if main.status == "valid":
		result.status = "loaded"
		result.state = main.state
	elif backup.status == "incompatible":
		return _failure("SAVE_INCOMPATIBLE", "future_backup", checks)
	elif backup.status == "valid":
		result.status = "recovered_backup"
		result.state = backup.state
	elif temp.status == "incompatible":
		return _failure("SAVE_INCOMPATIBLE", "future_temporary", checks)
	elif "unreadable" in slots:
		return _failure("SAVE_WRITE_FAILED", "unreadable_slot", checks)
	elif temp.status == "valid":
		result.status = "temporary_available"
		result.error_code = "SAVE_CORRUPT"
		result.temporary_checksum = temp.state.checksum
	elif slots.count("missing") != 3:
		return _failure("SAVE_CORRUPT", "no_valid_slot", checks)
	# Even when we can show a usable snapshot, don't overwrite an unknown version.
	if "incompatible" in slots or "unreadable" in slots:
		result.write_blocked = true
		result.block_code = "SAVE_INCOMPATIBLE" if "incompatible" in slots else "SAVE_WRITE_FAILED"
	return result


func _publish(candidate: Dictionary, before: Dictionary, previous_digest: String) -> Dictionary:
	if not _files.safe_paths():
		return _failure("SAVE_WRITE_FAILED", "unsafe_path")
	var main := _files.read_slot(Files.MAIN)
	var backup := _files.read_slot(Files.BAK)
	if main.status == "incompatible" or backup.status == "incompatible":
		return _failure("SAVE_INCOMPATIBLE", "future_slot")
	if main.status == "unreadable" or backup.status == "unreadable":
		return _failure("SAVE_WRITE_FAILED", "unreadable_slot")
	if main.status != before.main_status or backup.status != before.backup_status:
		return _failure("SAVE_WRITE_FAILED", "target_changed")
	var rotate: bool = main.status == "valid"
	if rotate and main.state.checksum != previous_digest:
		return _failure("SAVE_WRITE_FAILED", "primary_changed")
	if not rotate and backup.status == "valid" and backup.state.checksum != previous_digest:
		return _failure("SAVE_WRITE_FAILED", "backup_changed")
	# Never repair then rotate. Publish the candidate once, keeping a good recovery
	# backup byte-for-byte in place, including when the old primary was absent.
	var operation := _files.publish(main.status != "missing", rotate)
	return _reconcile(candidate, main, previous_digest, operation)


func _reconcile(candidate: Dictionary, before: Dictionary, digest: String, operation: Dictionary) -> Dictionary:
	if not _files.safe_paths():
		return _failure("SAVE_WRITE_FAILED", "commit_uncertain", operation)
	var main := _files.read_slot(Files.MAIN)
	var backup := _files.read_slot(Files.BAK)
	var temp := _files.read_slot(Files.TMP)
	operation.main = main.reason
	operation.backup = backup.reason
	operation.temporary = temp.reason
	var pending: bool = operation.get("pending", false) or _files.writer_pending()
	var backup_ok: bool = digest.is_empty() or backup.state.get("checksum") == digest
	var temporary_ok: bool = temp.status == "missing" or (
		temp.status == "valid" and temp.state.get("checksum") == candidate.checksum
	)
	var backup_bad: bool = backup.status not in ["missing", "valid"]
	if main.status == "valid" and main.state.checksum == candidate.checksum:
		var degraded: bool = (
			pending or operation.get("exit_code", 0) != 0 or not backup_ok or not temporary_ok
			or backup_bad
		)
		return {
			"error_code": null, "status": "saved_degraded" if degraded else "saved",
			"state": main.state, "checks": operation, "write_blocked": degraded,
			"block_code": "SAVE_WRITE_FAILED" if degraded else "",
		}
	# A child can still complete after a timeout. A locked, corrupt or unrelated
	# primary cannot be declared rolled back. Never replay a request in this state.
	var old_verified: bool = main.status == "valid" and main.state.checksum == digest
	var not_moved: bool = (
		main.status == before.status and main.status in ["missing", "corrupt"]
		and backup_ok and temp.state.get("checksum") == candidate.checksum
	)
	if not pending and (old_verified or not_moved):
		return _failure("SAVE_WRITE_FAILED", operation.step, operation)
	return _failure("SAVE_WRITE_FAILED", "commit_uncertain", operation)


func _failure(code: String, step: String, checks: Dictionary = {}) -> Dictionary:
	# Deterministic failures (temporary write, backup write, path race) leave the
	# old snapshot intact and may be retried. Only protected slots or an unknown
	# commit result latch writes until a fresh verified load.
	var blocked := code == "SAVE_INCOMPATIBLE" or step in [
		"protected_slot", "commit_uncertain", "future_main", "future_backup",
		"future_temporary", "future_slot", "unreadable_slot", "no_valid_slot",
	]
	return {
		"error_code": code, "status": step, "state": {}, "checks": checks,
		"write_blocked": blocked, "block_code": code if blocked else "",
	}
