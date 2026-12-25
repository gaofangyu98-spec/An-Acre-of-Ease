extends RefCounted
## Immutable v1 definitions. Preloading this script includes the data in the PCK.

const SCHEMA_ID := "yi_mu_xian_save"
const SAVE_VERSION := 1
const PROTOCOL_VERSION := 1
const MAX_STACK := 99
const MAX_GOLD := 1_000_000_000
const HISTORY_LIMIT := 100
# Godot's JSON decoder uses doubles. Never round a counter on a save/load cycle.
const MAX_COUNTER := 9_007_199_254_740_991

const TILE_IDS := [
	"r0c0", "r0c1", "r0c2",
	"r1c0", "r1c1", "r1c2",
	"r2c0", "r2c1", "r2c2",
]
const START_SEEDS := 6
const SEED_ID := "seed_radish"
const CROP_ID := "radish"
const SEED_PRICE := 2
const SELL_PRICE := 5
const YIELD_COUNT := 1
const GROWTH_DAYS := 2
const STAGE_IDS := ["stage_00", "stage_01", "stage_02"]
const ORDER_ID := "order_radish_01"
const ORDER_COUNT := 3
const REWARD_GOLD := 18
const EXPANSION_ID := "expansion_row_01"
const EXPANSION_COST := 36
const UNLOCK_IDS := ["r2c0", "r2c1", "r2c2"]
const GRANT_SEEDS := 3


static func snapshot() -> Dictionary:
	return {
		"protocol_version": PROTOCOL_VERSION,
		"max_stack": MAX_STACK, "max_gold": MAX_GOLD,
		"seed": {"item_id": SEED_ID, "seed_price": SEED_PRICE},
		"crop": {
			"crop_id": CROP_ID, "sell_price": SELL_PRICE, "yield_count": YIELD_COUNT,
			"growth_days": GROWTH_DAYS, "stage_ids": STAGE_IDS.duplicate(),
		},
		"order": {
			"order_id": ORDER_ID, "item_id": CROP_ID,
			"quantity": ORDER_COUNT, "reward_gold": REWARD_GOLD,
		},
		"expansion": {
			"expansion_id": EXPANSION_ID, "cost": EXPANSION_COST,
			"unlocks": UNLOCK_IDS.duplicate(), "item_id": SEED_ID, "quantity": GRANT_SEEDS,
		},
	}
