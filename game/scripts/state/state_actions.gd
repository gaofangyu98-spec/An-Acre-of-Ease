extends RefCounted
## Deterministic game rules apart from a new crop's UUID. No I/O and no live state writes.

const Rules := preload("res://game/data/farm_rules.gd")
const State := preload("res://game/scripts/state/game_state.gd")
const ENVELOPE := ["protocol_version", "action_id", "type", "expected_revision", "payload"]


static func check_request(state: Dictionary, request: Variant) -> String:
	if not State.fields(request, ENVELOPE):
		return "INVALID_ACTION"
	if not request.protocol_version is int or request.protocol_version != Rules.PROTOCOL_VERSION:
		return "INVALID_ACTION"
	if not request.type is String or not request.payload is Dictionary:
		return "INVALID_ACTION"
	if not State.is_uuid(request.action_id) or not request.expected_revision is int:
		return "INVALID_ACTION"
	if request.expected_revision != state.state_revision:
		return "STALE_REVISION"
	for id: String in state.recent_action_ids:
		if id.nocasecmp_to(request.action_id) == 0:
			return "DUPLICATE_ACTION"
	if state.state_revision >= Rules.MAX_COUNTER:
		return "RESOURCE_OVERFLOW"
	return ""


# Caller supplies a private deep copy and an already checked envelope.
static func apply(candidate: Dictionary, request: Dictionary) -> String:
	var error := _dispatch(candidate, request.type, request.payload)
	if not error.is_empty():
		return error
	var log_ids: Array = candidate.recent_action_ids
	if log_ids.size() == Rules.HISTORY_LIMIT:
		log_ids.pop_front()
	log_ids.append(request.action_id)
	candidate.state_revision += 1
	return ""


static func _dispatch(state: Dictionary, kind: String, payload: Dictionary) -> String:
	match kind:
		"till_tile", "plant_radish", "water_tile", "harvest_crop":
			return _field_action(state, kind, payload)
		"advance_day":
			if not State.integer(payload.get("amount"), 1, 1):
				return "INVALID_QUANTITY"
			if payload.size() != 1:
				return "INVALID_ACTION"
			return _advance_day(state)
		"buy_seed", "sell_produce":
			return _trade(state.economy, kind == "buy_seed", payload)
		"fulfill_order":
			if not State.equals_id(payload.get("order_id"), Rules.ORDER_ID):
				return "INVALID_ORDER"
			if payload.has("quantity"):
				return "INVALID_QUANTITY"
			if payload.size() != 1:
				return "INVALID_ACTION"
			return _fulfill_order(state)
		"purchase_expansion":
			if not State.equals_id(payload.get("expansion_id"), Rules.EXPANSION_ID):
				return "INVALID_EXPANSION"
			if payload.has("quantity"):
				return "INVALID_QUANTITY"
			if payload.size() != 1:
				return "INVALID_ACTION"
			return _expand(state)
	return "INVALID_ACTION"


static func _field_action(state: Dictionary, kind: String, payload: Dictionary) -> String:
	if not payload.get("tile_id") is String or payload.tile_id not in Rules.TILE_IDS:
		return "INVALID_TILE"
	if kind == "plant_radish" and payload.has("crop_id"):
		if not State.equals_id(payload.crop_id, Rules.CROP_ID):
			return "INVALID_CROP"
		if payload.size() != 2:
			return "INVALID_ACTION"
	elif payload.size() != 1:
		return "INVALID_ACTION"
	var tile := State.by_id(state.farm.tiles, "tile_id", payload.tile_id)
	if tile.is_empty():
		return "INVALID_TILE"
	if not tile.unlocked:
		return "TILE_LOCKED"
	if kind == "till_tile":
		if tile.soil_state != "untilled":
			return "INVALID_ACTION"
		tile.soil_state = "tilled"
		return ""
	if tile.soil_state != "tilled":
		return "TILE_NOT_TILLED"
	if kind == "plant_radish":
		return _plant(state, tile)
	var crop := State.by_id(state.farm.crops, "instance_id", tile.crop_instance_id)
	if crop.is_empty():
		return "INVALID_CROP"
	if kind == "water_tile":
		if crop.growth_days == Rules.GROWTH_DAYS:
			return "CROP_ALREADY_MATURE"
		if tile.watered_today:
			return "ALREADY_WATERED"
		tile.watered_today = true
		return ""
	if crop.growth_days != Rules.GROWTH_DAYS:
		return "CROP_NOT_MATURE"
	if state.economy.items[Rules.CROP_ID] > Rules.MAX_STACK - Rules.YIELD_COUNT:
		return "INVENTORY_FULL"
	state.economy.items[Rules.CROP_ID] += Rules.YIELD_COUNT
	state.farm.crops.erase(crop)
	tile.crop_instance_id = null
	return ""


static func _plant(state: Dictionary, tile: Dictionary) -> String:
	if tile.crop_instance_id != null:
		return "CROP_EXISTS"
	if state.economy.items[Rules.SEED_ID] < 1:
		return "INSUFFICIENT_SEEDS"
	var id := State.uuid()
	if id.is_empty():
		return "INVALID_STATE"
	state.economy.items[Rules.SEED_ID] -= 1
	tile.crop_instance_id = id
	state.farm.crops.append({
		"instance_id": id, "crop_id": Rules.CROP_ID,
		"planted_day": state.time.day, "growth_days": 0,
	})
	return ""


static func _advance_day(state: Dictionary) -> String:
	if state.time.day >= Rules.MAX_COUNTER:
		return "RESOURCE_OVERFLOW"
	for tile: Dictionary in state.farm.tiles:
		if tile.watered_today:
			var crop := State.by_id(state.farm.crops, "instance_id", tile.crop_instance_id)
			if crop.is_empty():
				return "INVALID_STATE"
			if crop.growth_days < Rules.GROWTH_DAYS:
				crop.growth_days += 1
	state.time.day += 1
	for tile: Dictionary in state.farm.tiles:
		tile.watered_today = false
	return ""


static func _trade(economy: Dictionary, buying: bool, payload: Dictionary) -> String:
	var item_id: String = Rules.SEED_ID if buying else Rules.CROP_ID
	if not State.equals_id(payload.get("item_id"), item_id):
		return "INVALID_ITEM"
	if not State.integer(payload.get("quantity"), 1, Rules.MAX_STACK):
		return "INVALID_QUANTITY"
	if payload.size() != 2:
		return "INVALID_ACTION"
	var quantity: int = payload.quantity
	if buying:
		var cost := Rules.SEED_PRICE * quantity
		if economy.gold < cost:
			return "INSUFFICIENT_GOLD"
		if economy.items[item_id] > Rules.MAX_STACK - quantity:
			return "INVENTORY_FULL"
		economy.gold -= cost
		economy.items[item_id] += quantity
	else:
		var income := Rules.SELL_PRICE * quantity
		if economy.items[item_id] < quantity:
			return "INSUFFICIENT_INVENTORY"
		if economy.gold > Rules.MAX_GOLD - income:
			return "RESOURCE_OVERFLOW"
		economy.items[item_id] -= quantity
		economy.gold += income
	return ""


static func _fulfill_order(state: Dictionary) -> String:
	if Rules.ORDER_ID in state.orders.history:
		return "ORDER_ALREADY_SETTLED"
	if state.economy.items[Rules.CROP_ID] < Rules.ORDER_COUNT:
		return "ORDER_REQUIREMENTS_NOT_MET"
	if state.economy.gold > Rules.MAX_GOLD - Rules.REWARD_GOLD:
		return "RESOURCE_OVERFLOW"
	state.economy.items[Rules.CROP_ID] -= Rules.ORDER_COUNT
	state.economy.gold += Rules.REWARD_GOLD
	state.orders.active.erase(Rules.ORDER_ID)
	state.orders.history.append(Rules.ORDER_ID)
	return ""


static func _expand(state: Dictionary) -> String:
	if Rules.EXPANSION_ID in state.farm.expansion.purchased_ids:
		return "EXPANSION_ALREADY_PURCHASED"
	if state.economy.gold < Rules.EXPANSION_COST:
		return "INSUFFICIENT_GOLD"
	if state.economy.items[Rules.SEED_ID] > Rules.MAX_STACK - Rules.GRANT_SEEDS:
		return "INVENTORY_FULL"
	state.economy.gold -= Rules.EXPANSION_COST
	state.economy.items[Rules.SEED_ID] += Rules.GRANT_SEEDS
	for tile: Dictionary in state.farm.tiles:
		if tile.tile_id in Rules.UNLOCK_IDS:
			tile.unlocked = true
	state.farm.expansion.purchased_ids.append(Rules.EXPANSION_ID)
	return ""
