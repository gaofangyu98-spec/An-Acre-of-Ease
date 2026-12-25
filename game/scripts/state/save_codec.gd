extends RefCounted
## Compact UTF-8, recursively sorted object keys, array order preserved, integer tokens only.

const State := preload("res://game/scripts/state/game_state.gd")
const Rules := preload("res://game/data/farm_rules.gd")


static func checksum(state: Dictionary) -> String:
	var body := state.duplicate()
	body.erase("checksum")
	return JSON.stringify(body, "", true).sha256_text()


static func encode(state: Dictionary) -> String:
	return JSON.stringify(state, "", true)


static func record(status: String, reason: String, state: Dictionary = {}) -> Dictionary:
	return {"status": status, "reason": reason, "state": state}


static func decode(text: String) -> Dictionary:
	var json := JSON.new()
	if json.parse(text) != OK or not json.data is Dictionary:
		return record("corrupt", "json")
	var state: Dictionary = json.data
	var version: Variant = state.get("save_version")
	# A future schema may have different fields and checksum rules. Never rewrite it.
	if (version is float or version is int) and version > Rules.SAVE_VERSION:
		return record("incompatible", "future_version")
	if not _restore_integers(state) or not State.valid(state):
		return record("corrupt", "fields")
	# v1 only contains ASCII IDs/enums without whitespace or escapes. Re-encode in
	# input order: reject 1.0, exponents, duplicate keys and permissive JSON trailing commas.
	var compact := text.replace(" ", "").replace("\t", "").replace("\r", "").replace("\n", "")
	if compact != JSON.stringify(state, "", false):
		return record("corrupt", "non_integer_or_invalid_json")
	if state.checksum != checksum(state):
		return record("corrupt", "checksum")
	return record("valid", "verified", state)


# Godot decodes every JSON number as a double. Never coerce request payloads this way.
static func _restore_integers(container: Variant, depth: int = 0) -> bool:
	if depth > 8:
		return false
	var keys: Array = container.keys() if container is Dictionary else range(container.size())
	for key in keys:
		var value: Variant = container[key]
		if value is Dictionary or value is Array:
			if not _restore_integers(value, depth + 1):
				return false
		elif value is float:
			if not is_finite(value) or value < 0 or value > Rules.MAX_COUNTER or floorf(value) != value:
				return false
			container[key] = int(value)
	return true
