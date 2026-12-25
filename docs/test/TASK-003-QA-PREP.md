# TASK-003-QA-PREP：v0.1.0 隔离回归准备

- **版本**：v0.1.0
- **上下文**：`context_revision=3`，快照状态 `ready`
- **负责人**：YiMuXian-QA
- **范围**：只新增 QA 独占测试入口和覆盖说明；不改生产代码、状态夹具、工程配置、基线文档或玩家目录。
- **依赖**：TASK-003-SAVE-FIX 返修结果；TASK-004 `Main.tscn` 和界面注入约定；TASK-002-TOOLS 提供固定 Godot 4.8-stable Standard。

## 隔离执行规则

所有测试只能从白名单隔离工程副本运行，不在项目根目录批量导入、导出或启动引擎：

```text
<Godot_v4.8-stable_win64.exe> --headless --path <isolated-project> --script res://tests/qa/run_qa_regression.gd
<Godot_v4.8-stable_win64.exe> --headless --path <isolated-project> --script res://tests/qa/run_client_contract.gd
```

QA 状态入口使用 `MemoryFiles` 注入，测试不会打开 `user://`，不会访问玩家存档，也不读取或复制密钥。真实 Windows I/O 只能在 System/Release 提供的独立 `YiMuXian_QA_AppData` 白名单目录执行，不能由本入口替代。

`capture_viewports.gd` 需要窗口化 OpenGL/兼容渲染环境（不可使用 `--headless`，无纹理的 headless renderer 会安全返回阻塞码 `2`）。输出目录和尺寸可通过白名单环境变量传入：

```powershell
$env:DSH_QA_OUTPUT = '<isolated-project>\\qa-screens-960x540'
$env:DSH_QA_SIZE = '960x540' # 可改为 1280x720 或 1920x1080
<Godot_v4.8-stable_win64.exe> --path <isolated-project> --script res://tests/qa/capture_viewports.gd
```

成功时输出 `initial_<size>.png`、`mature_<size>.png`、`expansion_<size>.png` 三张 PNG；截图只写入显式白名单目录。

## 当前回归入口

### `tests/qa/run_qa_regression.gd`

可重复的内存状态回归入口，覆盖：

- `CORE`：新局、3×3/6 开放/3 锁定、radish 两次浇水过日、收获保留 `tilled`。
- `RULE`：锁定地块、未翻土播种、重复浇水、成熟浇水、重复订单、重复扩建、非法数量、非法 ID。
- `SAVE`（内存替身）：每个关键状态动作后的重载一致性、写临时失败回滚、未来版本拒绝、临时文件须人工确认、错误确认不改文件。
- `INPUT` 的状态层部分：固定 action envelope、过期 revision、重复 action ID 不结算。
- `ECONOMY`：订单路线 `33 → 21 → 51 → 15`；全部直售路线 `30 → 18 → 48 → 12`；扩建解锁第三行并赠送 3 粒种子。

预期成功输出：

```text
TASK-003-QA-PREP checks=<非零整数> failures=0
```

### `tests/qa/run_client_contract.gd`

在 `Main.tscn` 落盘后运行，用于确认 Client 交付的最小 QA 注入/观察契约：

- `set_state_service(Service.new(Store.new(Memory.new())))`
- `is_busy()`
- `current_snapshot()`
- `current_panel()`
- `operation_finished`

若 `Main.tscn` 尚不存在，脚本输出 `client_contract=blocked` 并退出码 `2`，该结果是依赖未满足，不是通过或失败结论。脚本不创建场景、不带入生产包。

## 后续待实际执行的黑盒用例

| 编号 | 分组 | 用例 | 预期 | 依赖 |
|---|---|---|---|---|
| CORE-01 | CORE | 新局进入首屏 | 第 1 天、0 金币、6 种子、6 开放/3 锁定 | Main + 开发包 |
| CORE-02 | CORE | 六格两轮种植 | 每株两次有效浇水过日后成熟并收获 | 开发包 |
| CORE-03 | CORE | 订单路线 | 交 3 份后只能出售剩余 3 份；金币 33→21→51→15 | 开发包 |
| CORE-04 | CORE | 直售路线 | 两轮直售后金币 30→18→48→12 | 开发包 |
| CORE-05 | CORE | 扩建后继续经营 | 第三行全部解锁，赠 3 种子，可满播 9 格 | 开发包 |
| RULE-01 | RULE | 快速点击同一操作 | 只产生一个成功 revision/结算 | Main + 开发包 |
| RULE-02 | RULE | 过期 revision | 返回 `STALE_REVISION`，刷新快照，不自动重放 | Main + 开发包 |
| RULE-03 | RULE | 面板输入穿透 | 面板打开时世界地块不响应 | Main + 开发包 |
| SAVE-01 | SAVE | 每个关键动作关闭/重启 | 金币、库存、土地、作物、订单、revision 逐字段一致 | 隔离 AppData + 开发包 |
| SAVE-02 | SAVE | 主档损坏、备份有效 | 恢复备份并提示；不把坏主档覆盖有效备份 | System 返修 + 真实 I/O |
| SAVE-03 | SAVE | 备份校验失败/提交不确定 | `saved_degraded` 或 `commit_uncertain`；`write_blocked=true`；不可重放 | System 返修 + 真实 I/O |
| SAVE-04 | SAVE | 主备损坏、临时有效 | 不自动加载临时，人工确认摘要后才恢复 | 隔离 AppData |
| SAVE-05 | SAVE | 未来 `save_version` | `SAVE_INCOMPATIBLE`，不静默新建或覆盖 | 隔离 AppData |
| INPUT-01 | INPUT | 1–4、方向键、Enter、Esc | 工具切换和选格稳定，确认/返回不双触发 | Main + 开发包 |
| INPUT-02 | INPUT | 关闭/暂停/恢复 | 不隐式过日、不产生离线生长或收益 | Main + 开发包 |
| ECONOMY-01 | ECONOMY | 零资源、99 堆叠、金币上限 | 非法或溢出动作整次拒绝，账目不变 | 状态入口 + 开发包 |
| BUILD-01 | BUILD | 开发包启动 | Windows x86_64 直接进入主场景，资源完整 | TASK-006A |
| UI-01 | UI | 960×540/1280×720/1920×1080 | 无裁切、重叠、文字溢出；保存/错误提示可读 | Main + 占位资源 |
| UI-02 | UI | 首屏/成熟/扩建截图 | 三个阶段均保存 viewport PNG，供 QA/Designer 复核 | Main + 开发包 |

## 放行条件

- `run_qa_regression.gd` 在固定 Godot 4.8-stable Standard、隔离工程中退出码为 0。
- TASK-003-SAVE-FIX 的 SAVE-01/02/03 由 QA 独立复测，无 P0/P1。
- TASK-004 Client 契约脚本退出码为 0，且真实输入、面板穿透和三种窗口尺寸均有证据。
- 真实 Windows I/O、开发包启动、viewport 截图和干净环境构建分别记录；内存替身通过不得替代这些证据。
