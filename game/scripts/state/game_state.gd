extends RefCounted
## v1 data only. State dictionaries are private to StateService; snapshots are deep copies.

const Rules := preload("res://game/data/farm_rules.gd")
const ROOT_FIELDS := [
	"schema_id", "save_version", "save_id", "state_revision", "time", "weather",
	"economy", "farm", "orders", "recent_action_ids", "checksum",
]
const TILE_FIELDS := ["tile_id", "unlocked", "soil_state", "watered_today", "crop_instance_id"]
const CROP_FIELDS := ["instance_id", "crop_id", "planted_day", "growth_days"]


static func uuid() -> String:
	var bytes := Crypto.new().generate_random_bytes(16)
	if bytes.size() != 16:
		return ""
	bytes[6] = (bytes[6] & 0x0f) | 0x40
	bytes[8] = (bytes[8] & 0x3f) | 0x80
	var hex := bytes.hex_encode()
	return "%s-%s-%s-%s-%s" % [
		hex.substr(0, 8), hex.substr(8, 4), hex.substr(12, 4), hex.substr(16, 4), hex.substr(20),
	]


static func is_uuid(value: Variant) -> bool:
	if not value is String or value.length() != 36:
		return false
	for i in range(36):
		if i in [8, 13, 18, 23]:
			if value[i] != "-":
				return false
		elif value[i] not in "0123456789abcdefABCDEF":
			return false
	return true


static func initial() -> Dictionary:
	var tiles := []
	for tile_id in Rules.TILE_IDS:
		tiles.append({
			"tile_id": tile_id, "unlocked": tile_id not in Rules.UNLOCK_IDS,
			"soil_state": "untilled", "watered_today": false, "crop_instance_id": null,
		})
	return {
		"schema_id": Rules.SCHEMA_ID, "save_version": Rules.SAVE_VERSION,
		"save_id": uuid(), "state_revision": 0, "recent_action_ids": [],
		"time": {"day": 1}, "weather": {"enabled": false, "id": "disabled"},
		"economy": {"gold": 0, "items": {Rules.SEED_ID: Rules.START_SEEDS, Rules.CROP_ID: 0}},
		"farm": {
			"width": 3, "height": 3, "tiles": tiles, "crops": [],
			"expansion": {"purchased_ids": []},
		},
		"orders": {"active": [Rules.ORDER_ID], "history": []},
		"checksum": "", # Filled by the codec immediately before persistence.
	}


static func fields(value: Variant, names: Array) -> bool:
	return value is Dictionary and value.size() == names.size() and value.has_all(names)


static func integer(value: Variant, low: int, high: int) -> bool:
	return value is int and value >= low and value <= high


static func equals_id(value: Variant, expected: String) -> bool:
	return value is String and value == expected


static func by_id(rows: Array, key: String, value: Variant) -> Dictionary:
	for row: Dictionary in rows:
		if row[key] == value:
			return row
	return {}


# Strict v1: do not silently drop fields from an unknown schema or invent missing resources.
# The codec validates the checksum separately, after checking these semantic invariants.
static func valid(state: Dictionary) -> bool:
	if not fields(state, ROOT_FIELDS) or not state.checksum is String:
		return false
	if not equals_id(state.schema_id, Rules.SCHEMA_ID) or not is_uuid(state.save_id):
		return false
	if not state.save_version is int or state.save_version != Rules.SAVE_VERSION:
		return false
	if not integer(state.state_revision, 0, Rules.MAX_COUNTER):
		return false
	if not _valid_log(state.recent_action_ids, state.state_revision):
		return false
	if not fields(state.time, ["day"]) or not integer(state.time.day, 1, Rules.MAX_COUNTER):
		return false
	if state.time.day - 1 > state.state_revision:
		return false
	if not fields(state.weather, ["enabled", "id"]) or not state.weather.enabled is bool:
		return false
	if state.weather.enabled or not equals_id(state.weather.id, "disabled"):
		return false
	if not _valid_economy(state.economy) or not _valid_orders(state.orders):
		return false
	if not _valid_farm(state.farm, state.time.day):
		return false
	return state.state_revision != 0 or _is_initial(state)


static func _valid_log(ids: Variant, revision: int) -> bool:
	if not ids is Array or ids.size() != mini(revision, Rules.HISTORY_LIMIT):
		return false
	var seen := {}
	for id in ids:
		if not is_uuid(id) or seen.has(id.to_lower()):
			return false
		seen[id.to_lower()] = true
	return true


static func _valid_economy(economy: Variant) -> bool:
	if not fields(economy, ["gold", "items"]) or not integer(economy.gold, 0, Rules.MAX_GOLD):
		return false
	if not fields(economy.items, [Rules.SEED_ID, Rules.CROP_ID]):
		return false
	return (
		integer(economy.items[Rules.SEED_ID], 0, Rules.MAX_STACK)
		and integer(economy.items[Rules.CROP_ID], 0, Rules.MAX_STACK)
	)


static func _valid_orders(orders: Variant) -> bool:
	if not fields(orders, ["active", "history"]):
		return false
	if not orders.active is Array or not orders.history is Array:
		return false
	if orders.active.size() + orders.history.size() != 1:
		return false
	var entry: Array = orders.history if orders.active.is_empty() else orders.active
	return equals_id(entry[0], Rules.ORDER_ID)


static func _valid_farm(farm: Variant, day: int) -> bool:
	if not fields(farm, ["width", "height", "tiles", "crops", "expansion"]):
		return false
	if not integer(farm.width, 3, 3) or not integer(farm.height, 3, 3):
		return false
	if not farm.tiles is Array or farm.tiles.size() != Rules.TILE_IDS.size():
		return false
	if not farm.crops is Array or farm.crops.size() > farm.tiles.size():
		return false
	if not fields(farm.expansion, ["purchased_ids"]) or not farm.expansion.purchased_ids is Array:
		return false
	var purchases: Array = farm.expansion.purchased_ids
	if purchases.size() > 1 or (purchases.size() == 1 and not equals_id(purchases[0], Rules.EXPANSION_ID)):
		return false
	var unclaimed := {}
	for crop in farm.crops:
		if not fields(crop, CROP_FIELDS) or not is_uuid(crop.instance_id):
			return false
		var key: String = crop.instance_id.to_lower()
		if unclaimed.has(key) or not equals_id(crop.crop_id, Rules.CROP_ID):
			return false
		if not integer(crop.planted_day, 1, day):
			return false
		if not integer(crop.growth_days, 0, mini(Rules.GROWTH_DAYS, day - crop.planted_day)):
			return false
		unclaimed[key] = crop
	var seen := {}
	for tile in farm.tiles:
		if not fields(tile, TILE_FIELDS) or not tile.tile_id is String:
			return false
		if tile.tile_id not in Rules.TILE_IDS or seen.has(tile.tile_id):
			return false
		seen[tile.tile_id] = true
		var open: bool = tile.tile_id not in Rules.UNLOCK_IDS or not purchases.is_empty()
		if not _valid_tile(tile, open, unclaimed):
			return false
	return unclaimed.is_empty()


static func _valid_tile(tile: Dictionary, unlocked: bool, unclaimed: Dictionary) -> bool:
	if not tile.unlocked is bool or tile.unlocked != unlocked or not tile.watered_today is bool:
		return false
	if not tile.soil_state is String or tile.soil_state not in ["untilled", "tilled"]:
		return false
	if not unlocked and tile.soil_state != "untilled":
		return false
	if tile.crop_instance_id == null:
		return not tile.watered_today
	if not unlocked or tile.soil_state != "tilled" or not is_uuid(tile.crop_instance_id):
		return false
	var key: String = tile.crop_instance_id.to_lower()
	var crop: Dictionary = unclaimed.get(key, {})
	if crop.is_empty() or crop.instance_id != tile.crop_instance_id:
		return false
	unclaimed.erase(key) # A second reference to this crop will now fail.
	return not tile.watered_today or crop.growth_days < Rules.GROWTH_DAYS


static func _is_initial(state: Dictionary) -> bool:
	if state.economy.gold != 0 or state.economy.items[Rules.CROP_ID] != 0:
		return false
	if state.economy.items[Rules.SEED_ID] != Rules.START_SEEDS or state.orders.active.is_empty():
		return false
	if not state.farm.expansion.purchased_ids.is_empty() or not state.farm.crops.is_empty():
		return false
	for tile in state.farm.tiles:
		if tile.soil_state != "untilled":
			return false
	return true
