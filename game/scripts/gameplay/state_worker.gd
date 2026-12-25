extends RefCounted
## One StateService, one worker, one in-flight request. The worker has no scene references.
## We pass private dictionaries through the mutex; the main thread never touches the service.

const Service := preload("res://game/scripts/state/state_service.gd")

var _thread := Thread.new()
var _wake := Semaphore.new()
var _mutex := Mutex.new()
var _service: Service
var _job: Dictionary = {}
var _reply: Dictionary = {}
var _stopping := false
var _in_flight := false # main thread only


func open(service: Service) -> Error:
	_service = service if service != null else Service.new()
	return _thread.start(_run)


func send(operation: String, arguments: Dictionary = {}) -> bool:
	if _in_flight or _stopping or not _thread.is_started():
		return false
	_in_flight = true
	_mutex.lock()
	_job = {"operation": operation, "arguments": arguments.duplicate(true)}
	_mutex.unlock()
	_wake.post()
	return true


func poll() -> Dictionary:
	if not _in_flight:
		return {}
	_mutex.lock()
	var result := _reply
	_reply = {}
	_mutex.unlock()
	if result.is_empty() and not _thread.is_alive():
		result = {"accepted": false, "status": "commit_uncertain", "write_blocked": true}
	_in_flight = result.is_empty()
	return result


func close() -> void:
	if not _thread.is_started():
		return
	_mutex.lock()
	_stopping = true
	_mutex.unlock()
	_wake.post()
	_thread.wait_to_finish()


func _run() -> void:
	while true:
		_wake.wait()
		_mutex.lock()
		var job := _job
		_job = {}
		var stop := _stopping
		_mutex.unlock()
		# A shutdown coinciding with dispatch must not discard the pending request.
		if not job.is_empty():
			var reply := _execute(job.operation, job.arguments)
			_mutex.lock()
			_reply = reply
			_mutex.unlock()
		if stop:
			return


func _execute(operation: String, args: Dictionary) -> Dictionary:
	match operation:
		"start":
			var initial := _service.start()
			initial.rules = _service.get_rules()
			return initial
		"save_game":
			return _service.save_game()
		"confirm_temporary_recovery":
			return _service.confirm_temporary_recovery(args.temporary_checksum)
		"load_game":
			return _service.load_game()
		_:
			var request := {
				"protocol_version": args.protocol_version,
				"action_id": _service.new_action_id(),
				"type": operation,
				"expected_revision": args.expected_revision,
				"payload": args.payload,
			}
			var result := _service.submit_action(request)
			if result.get("action_id") != request.action_id:
				return {"accepted": false, "status": "commit_uncertain", "write_blocked": true}
			if result.get("error_code") == "STALE_REVISION":
				result.snapshot = _service.get_snapshot()
			return result
