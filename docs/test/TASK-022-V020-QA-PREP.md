# TASK-022-V020-QA-PREP：v0.2.0 地图/移动/兼容定向测试准备

- **版本**：v0.2.0
- **上下文**：`context_revision=11`，快照状态 `ready`
- **负责人**：YiMuXian-QA
- **允许修改**：仅 `tests/`、`docs/test/`；隔离运行产物只写 `build/isolated/v020-qa-<唯一后缀>/`
- **禁止修改**：生产代码、`project.godot`、`export_presets.cfg`、资源、状态夹具源文件、存档格式、v0.1.0 R2 包和玩家存档
- **依赖**：阶段 2 的 `WorldMain.tscn`、`world_grid.gd`、`world_map.gd`、`world_player.gd`、`world_controller.gd`；System 的 v1 状态服务和既有 `initial_v1.json` / `watered_v1.json`；Godot `4.8.stable.official.6b1d9928d`

## 执行边界

所有执行必须使用新建的 `build/isolated/v020-qa-<唯一后缀>/` 副本。Godot、APPDATA、LOCALAPPDATA、TEMP、USERPROFILE 和日志均由 [run_v020_isolated.ps1](../../tests/qa/run_v020_isolated.ps1) 指向隔离路径；脚本使用 `MemoryFiles` 注入状态，不读取玩家 `user://`。禁止从项目根目录启动 Godot，禁止把测试探针或日志放入 v0.1.0 R2 最终包。

推荐命令（PowerShell）：

```powershell
$root = 'D:\Gao\一亩闲'
$qa = Join-Path $root ('build\isolated\v020-qa-' + [guid]::NewGuid().ToString('N').Substring(0,12))
& "$root\tools\build-v020-isolated.ps1" -Destination $qa
New-Item -ItemType Directory -Force -Path (Join-Path $qa 'tests\qa'),(Join-Path $qa 'tests\fixtures\state') | Out-Null
Copy-Item -LiteralPath "$root\tests\qa\run_v020_qa.gd" -Destination (Join-Path $qa 'tests\qa\run_v020_qa.gd')
Copy-Item -LiteralPath "$root\tests\fixtures\state\memory_files.gd","$root\tests\fixtures\state\initial_v1.json","$root\tests\fixtures\state\watered_v1.json" -Destination (Join-Path $qa 'tests\fixtures\state')
& "$root\tests\qa\run_v020_isolated.ps1" -ProjectDir $qa
```

脚本预期输出包含：

```text
GODOT_EXIT_CODE=0 SCRIPT_ERRORS=0 OTHER_ERRORS=0
R2_UNCHANGED=True
```

Godot 在本机可能额外输出 `ERROR: Failed to read the root certificate store.`；运行器将该已知环境警告单独记录，不将其计入 `OTHER_ERRORS`。

`tools/build-v020-isolated.ps1 -Destination <新隔离目录>` 先从当前源码和已验证的 v0.2 配置生成新项目副本（不使用 `-Export`）；随后准备测试夹具并运行 `run_v020_isolated.ps1`。构建入口默认从可追踪的源码配置取用，不依赖已过期的 `v020-release-tabfix-*` 临时目录。`run_v020_isolated.ps1` 核对 v0.2.0 `WorldMain.tscn` 入口，并在运行前后校验 R2 的四文件清单、EXE/PCK 哈希和无目录状态；它不会启动 R2。

## 覆盖矩阵

| 分组 | 契约/场景 | 本次入口与判定 |
|---|---|---|
| MOVE | WASD/方向键 InputMap、水平/垂直移动、反向/停止、斜向不加速 | `run_v020_qa.gd`：InputMap action 事件存在；`world_player.step()` 正向移动、归一化斜向；窗口场景仍由 `WorldMain` 消费移动。失焦、真实长按和真人键盘仍需窗口回归。 |
| COLLISION | 24×16 世界、四边界、九块田碰撞、田间可走空间 | 场景节点和地图碰撞体数量核对；多帧移动撞四边界及田块碰撞后不得越界/穿田。真实可达性必须再做窗口路线覆盖 6/6、9/9 中心田块。 |
| CAMERA | Camera2D 跟随 Player、0/0/1536/1024 限制、HUD 在 CanvasLayer | 场景结构和运行时父子关系、限制值、CanvasLayer 分层检查；平滑跟随和三种分辨率画面属于里程碑窗口/截图测试。 |
| INTERACT | 最近目标、`79/80/81 px`、面朝优先、固定 ID 兜底、无目标、锁地 | 直接核对 `world_grid.gd` 的数学边界和并列排序；运行时核对 `current_target()`、锁地不提交、无目标不提交。隔障碍语义和人工提示需窗口回归。 |
| FARM | 锄地、播种、浇水、过日、收获 | 内存状态入口验证现有动作；运行时用 `1` + E、`2` + Space 验证近地两动作各一次；完整两轮由 ECONOMY/里程碑窗口覆盖。 |
| INPUT | 1–4、WASD/方向键、E/Space、Tab、Esc、Enter；忙碌/手账/暂停/保存锁；按下沿 | InputMap 逐项核对；运行时重复 E/Space 只产生一个 revision，手账/暂停/忙碌时不提交；Enter/订单/商店/保存退出需窗口测试补充。 |
| SAVE | 直接读 v1 初始/已浇水样例；移动不增 revision、不写盘；动作后 11 根键、checksum、重载一致 | 两个 v1 fixture 直接注入 `WorldMain`；比较移动前后 snapshot 与 `MemoryFiles.publishes`；已浇水样例执行过日并经新 Service 重载。真实 Windows 三槽 I/O、坏主/好备、未来版本沿用 v0.1 回归并需在 v0.2 产物中复核。 |
| ECONOMY | 订单路线 `33→21→51→15`、直售路线 `30→18→48→12`、扩建赠种、9 格开放、重复订单/扩建拒绝 | 两条内存路线逐动作核对 revision、金币、库存和 9 格开放；不把内存测试当作窗口试玩。 |
| BUILD/R2 | v0.2 WorldMain 入口、独立副本、v0.1 R2 不污染 | PowerShell 入口在运行前后检查 R2 递归 4 文件/0 目录、EXE/PCK 固定哈希和 unchanged；本任务不生成 v0.2 发布包。 |

## 结果分级

- **PASS（定向）**：脚本退出码为 0、`checks>0 failures=0`、日志无脚本/编译/资源加载错误、R2 unchanged。
- **FAIL**：任一 P0/P1、生产目录或 R2 被写入、旧档字段漂移、移动提交农业动作、碰撞越界、或测试入口不在隔离副本。
- **BLOCKED**：固定 Godot/模板缺失、WorldMain/客户端接口未就绪或副本不满足白名单；不能把未执行写成通过。

## 证据与未覆盖边界

本脚本是单元/契约/场景和内存兼容定向检查，不替代：

1. 可见 Windows 导出包的纯键盘两轮人工/自动化闭环；
2. 960×540、1280×720、1920×1080 窗口截图与 Camera 视觉检查；
3. 真实 Windows 三槽 I/O、旧档重启逐字段核对、坏主/备份/`.tmp` 故障恢复；
4. 失焦、物理长按、输入竞争、鼠标辅助和真人试玩；
5. 干净机器、断电、磁盘耗尽和杀毒软件长期占锁。

发现缺陷时只在 `docs/bug-reports/` 新建带复现证据的报告，并注明 P0/P1/P2/P3、隔离路径、命令、日志和是否可以独立复现；没有证据不得判断已修复。
