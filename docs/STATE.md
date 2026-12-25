# v0.1.0 状态与存档协议

本文件是系统状态、动作校验和存档格式的唯一权威。客户端只能提交动作并消费系统返回的快照，不得自行修改持久化字段。

## 一、持久化版本与顶层状态

存档按 `save_version` 校验。`protocol_version` 仅用于动作请求及 `get_rules()` 暴露的调用约定，不属于存档顶层字段，不在状态快照或存档 checksum 输入中添加它。v1 的 11 个根键以本节 JSON 示例为准，严格校验未知和缺失字段。

- `schema_id`：`yi_mu_xian_save`
- `save_version`：`1`
- `state_revision`：从 0 开始的非负整数；每次成功状态变更恰好加 1
- `save_id`：UUID；新局生成，读档时保持
- `checksum`：去除 checksum 字段后规范化 JSON 的 SHA-256，小写十六进制

建议结构：

```json
{
  "save_version": 1,
  "schema_id": "yi_mu_xian_save",
  "save_id": "uuid",
  "state_revision": 0,
  "time": { "day": 1 },
  "weather": { "enabled": false, "id": "disabled" },
  "economy": { "gold": 0, "items": { "seed_radish": 6, "radish": 0 } },
  "farm": {
    "width": 3,
    "height": 3,
    "tiles": [],
    "crops": [],
    "expansion": { "purchased_ids": [] }
  },
  "orders": {
    "active": ["order_radish_01"],
    "history": []
  },
  "recent_action_ids": [],
  "checksum": "sha256"
}
```

## 二、固定地图与地块

农场固定为 3×3，共 9 个唯一地块：`r0c0` 至 `r2c2`。

- 初始开放：`r0c0`、`r0c1`、`r0c2`、`r1c0`、`r1c1`、`r1c2`。
- 初始锁定、扩建后开放：`r2c0`、`r2c1`、`r2c2`。
- 每个 tile 字段：`tile_id`、`unlocked`、`soil_state`、`watered_today`、`crop_instance_id`。
- `soil_state` 仅允许 `untilled`、`tilled`；浇水不是持久化土壤枚举，而是 `watered_today=true` 的当天标记。
- `crop_instance_id=null` 表示没有作物；否则必须指向唯一作物实例。
- 收获后保留 `tilled`，不回到 `untilled`。

## 三、作物与配置

v0.1.0 只允许 `crop_id=radish`，不得写入 `turnip` 或其他作物。

作物实例字段：

- `instance_id`：唯一 UUID。
- `crop_id`：固定为 `radish`。
- `planted_day`：整数，必须不大于当前 `day`。
- `growth_days`：整数范围 `0..2`；不重复保存可推导的成熟布尔值。

逻辑阶段：

| `growth_days` | 逻辑阶段 | 可执行操作 |
|---:|---|---|
| 0 | `stage_00` 种子/刚播种 | 可浇水，不可收获 |
| 1 | `stage_01` 幼苗/生长中 | 可浇水，不可收获 |
| 2 | `stage_02` 成熟 | 可收获；再次浇水返回错误且不改变状态 |

每次有效“浇水后结束今天”，未成熟作物 `growth_days + 1`，上限为 2。视觉资源可预留 `stage_03`、`stage_04`，但它们不是 v0.1.0 的逻辑阶段、协议字段或 P0 资源。

固定配置：

```text
seed_radish: seed_price=2
radish: sell_price=5, yield_count=1, growth_days=2
order_radish_01: requires radish x3, reward_gold=18, one-shot
expansion_row_01: cost=36, unlocks=[r2c0,r2c1,r2c2], grants seed_radish x3, one-shot
```

## 四、时间与跨日

- 初始 `time.day=1`。
- 唯一推进动作是 `advance_day(1)`；`amount` 不允许为 0、负数或大于 1。
- 过日结算顺序：读取当天 `watered_today` → 对已浇水且未成熟作物增加 1 成长日 → `day += 1` → 所有地块 `watered_today=false` → 保存。
- 漏浇不生长、不枯萎、不倒退；成熟作物不会自动消失。
- 不读取系统墙上时钟；关闭游戏、暂停和重新打开不会推进时间，也不会产生离线收益。
- `weather` 仅为兼容字段，v0.1.0 必须是 `enabled=false,id=disabled`；其他值拒绝加载。

## 五、动作协议

所有状态变更动作必须携带：

```json
{
  "protocol_version": 1,
  "action_id": "uuid",
  "type": "action_name",
  "expected_revision": 0,
  "payload": {}
}
```

允许动作：

- `till_tile`
- `plant_radish`
- `water_tile`
- `advance_day`
- `harvest_crop`
- `buy_seed`
- `sell_produce`
- `fulfill_order`
- `purchase_expansion`

处理规则：

1. `expected_revision != state_revision` 时返回 `STALE_REVISION`，状态完全不变。
2. `recent_action_ids` 最多保留 100 个成功动作 ID，按成功顺序 FIFO；新增成功动作时追加，超限先淘汰最旧项，并随存档持久化、读档恢复。列表中已有的 `action_id` 返回 `DUPLICATE_ACTION`，不改变状态或 revision。
3. 先在状态副本执行，再完整校验并保存；保存成功后才替换内存状态。
4. 任意失败动作不得改变金币、库存、土地、作物、订单或 revision。
5. 客户端请求期间必须有交互锁，防止长按或重复点击；不能只依赖 revision。

动作 payload 约束：

- `till_tile`、`plant_radish`、`water_tile`、`harvest_crop`：必须携带 `tile_id`；`plant_radish` 不接受其他作物 ID。
- `advance_day`：必须携带 `amount=1`，不得省略、为 0、为负数或大于 1。
- `buy_seed`：必须携带 `item_id=seed_radish` 和正整数 `quantity`，范围 `1..99`。
- `sell_produce`：必须携带 `item_id=radish` 和正整数 `quantity`，范围 `1..99` 且不得超过当前库存。
- `fulfill_order`：必须携带 `order_id=order_radish_01`，不接受自定义数量；固定扣除 3 份 `radish`。
- `purchase_expansion`：必须携带 `expansion_id=expansion_row_01`，不接受数量字段。
- 数量为 0、负数、浮点或超出范围时返回 `INVALID_QUANTITY`；未知物品、订单或扩建 ID 返回对应的 `INVALID_ITEM`、`INVALID_ORDER` 或 `INVALID_EXPANSION`。

错误码至少包括：

```text
INVALID_ACTION, DUPLICATE_ACTION, STALE_REVISION, INVALID_TILE, TILE_LOCKED,
TILE_NOT_TILLED, CROP_EXISTS, INVALID_CROP, INVALID_ITEM, INVALID_ORDER,
INVALID_EXPANSION, INVALID_QUANTITY, INSUFFICIENT_SEEDS, ALREADY_WATERED,
CROP_ALREADY_MATURE, CROP_NOT_MATURE, INSUFFICIENT_GOLD,
INSUFFICIENT_INVENTORY, INVENTORY_FULL, ORDER_REQUIREMENTS_NOT_MET,
ORDER_ALREADY_SETTLED, EXPANSION_ALREADY_PURCHASED, RESOURCE_OVERFLOW,
INVALID_STATE, SAVE_CORRUPT, SAVE_INCOMPATIBLE, SAVE_WRITE_FAILED
```

## 六、资源边界与原子性

- `gold`、库存和数量必须是非负整数；禁止浮点、NaN、Infinity、负数和隐式截断。
- `MAX_STACK=99`；`MAX_GOLD=1_000_000_000`。超限时拒绝整次动作。
- 农场必须正好 9 个 tile；tile ID、作物实例 ID 和订单 ID 不得重复。
- 每个 tile 最多一个作物，每个作物只能被一个 tile 引用。
- 初始状态必须是 0 金币、6 粒种子、6 格开放、无作物、订单 active、扩建未购买。
- 扩建必须在同一事务中扣除 36 金币、解锁 3 格并增加 3 粒种子；任何一步失败都不得扣款。
- 订单和出售可以在同一轮发生，但必须扣除实际库存；同一份 `radish` 不能被重复使用。
- 一份订单完成后进入 history；再次提交返回 `ORDER_ALREADY_SETTLED`。

## 七、存档文件与恢复

路径均相对于 Godot `user://`：

- `savegame.json`：当前主存档
- `savegame.bak`：上一份有效主存档
- `savegame.tmp`：最近一次写入的暂存候选；可在成功后保留，它不证明已提交，不能抢占有效主档或备份。

三槽外允许一个只作互斥的空文件 `user://savegame.lock`，由进程持有排他句柄，不存状态、不参与读取优先级、不按存在与否判断锁、不删除。引擎内部临时文件不作为恢复来源。锁必须覆盖重新核对磁盘、更新和回读，拿不到就拒绝写入。原生安全写入的依据及限制见 [D-017](DECISIONS.md)。

保存流程：

1. 复制内存状态并执行动作。
2. 完整校验并生成规范化 JSON、checksum。
3. 写入 `savegame.tmp`，flush 并重新读取校验。
4. 保留上一份有效主存档为 `savegame.bak`。从有效备份恢复时必须保留该备份，不能将损坏主档轮换至备份位置。
5. 原子替换 `savegame.json`，回读主档并与候选校验值比对；若预期有备份，独立校验备份。不能只凭进程退出码或耗时判断动作是否已提交。
6. 确定未提交时返回 `SAVE_WRITE_FAILED`，保留旧进度，不提示成功。若主档已被确认是候选，则动作已提交，返回新快照；备份异常等风险同时用 `status=saved_degraded`、`write_blocked=true` 提示，不重放。不能确定是否提交时给出 `status=commit_uncertain`、`write_blocked=true`，禁写且不得自动重试，先核实实际落盘内容。上述仅细化运行时响应，不新增存档字段。

读取流程：

1. 主存档存在且校验成功时使用 `savegame.json`。
2. 主存档缺失、截断、checksum 不符或字段非法时尝试 `savegame.bak`，成功则显示已恢复提示。
3. `.tmp` 默认不优先使用；只有主存档和 `.bak` 都不可用且 `.tmp` 完整校验通过时，才允许人工确认恢复。
4. 主存档和备份都损坏时明确报错并保留原文件，不静默删除、覆盖或新建替代存档。

## 八、版本校验与未来迁移边界

- `save_version` 必须存在且为整数；当前只接受版本 1。
- 未来版本（`>1`）必须只读拒绝，不能由旧客户端覆盖。
- v0.1.0 不定义旧版本迁移函数，也不把未提供 fixture 的迁移作为验收项；实现未来版本时必须新增显式、幂等的 `migrate_vN_to_vN+1()` 和对应旧版本样例。
- 当前没有 v0 兼容格式；旧提案中的 `turnip`、50 初始金币、多作物和其他经济参数不得猜测转换为本版本。
- 缺少关键字段返回 `SAVE_CORRUPT`；只有明确标为可选的兼容字段可以使用默认值。

## 九、客户端接口边界

客户端可读系统快照和事件，但只能提交动作，不得直接写 `GameState`、存档文件、价格、成长天数、订单奖励或扩建奖励。系统返回至少包含 `accepted`、`action_id`、`state_revision`、`error_code`、`snapshot` 和 `status`。启动失败而没有快照时，允许 `{}` 和空 revision；不进入可操作农场或静默重建。保存恢复、迁移和 checksum 结果必须以可观察状态/事件提供给 UI 和 QA。`recovered_backup`、`recovered_temporary` 都须提示；仅 `temporary_available` 时可由玩家确认对应 `temporary_checksum` 恢复临时档。不可读、未来版本和不确定提交导致的 `write_blocked` 在重新核实前不可因普通拒绝而解除；客户端不得对这类响应自动重试或在关闭时写回。
