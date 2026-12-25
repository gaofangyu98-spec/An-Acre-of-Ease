# 《一亩闲》交接记录

context_revision: 9

## R9 · v0.1.0 Git 提交授权与基线准备

- 用户已授权：每完成一个版本后可适当提交到指定远程仓库；必须保留本地原始提交粒度，禁止 squash/rebase 或合并提交。
- 当前仅准备提交已验收冻结的 v0.1.0；v0.2.0 尚未开始实现，不得混入本次版本提交。
- 指定远程：`https://github.com/gaofangyu98-spec/An-Acre-of-Ease`；GitHub 账户：`gaofangyu98-spec`。不执行标签、GitHub Release、删除、存档格式修改或密钥相关操作。

## R8 · v0.1.0 最终本地交付验收通过

- Release 基于已验证 fresh 构建创建唯一最终目录 [release-v0.1.0-r2-20261225-225327-be32f2e5](../build/release-v0.1.0-r2-20261225-225327-be32f2e5)。递归实物为 4 个文件、0 个子目录、0 个禁入项：EXE、PCK、中文 README 和 MANIFEST。
- 最终 EXE 为 104,403,968 bytes，SHA-256 `24a683fa06058fe2cc99a98abcd3f5851e6a57eef9281636e7f70b91a1c66e7f`；PCK 为 148,092 bytes，SHA-256 `424c3b54427b595d0ae05c92720a967f95c5563fafd37f23be3a98519bfd82aa`。Godot 为 `4.8.stable.official.6b1d9928d`。
- [MANIFEST-SHA256.txt](../build/release-v0.1.0-r2-20261225-225327-be32f2e5/MANIFEST-SHA256.txt) 记录 85 条资源路径、87 个完整 PCK 索引项和 0 条禁入路径；README/MANIFEST 均通过 UTF-8 中文读取。
- QA 在包外全新隔离 APPDATA、LOCALAPPDATA、TEMP 和日志目录完成 [TASK-007-FINAL-QA-SMOKE-R2](../build/qa-final-007-r2-6761da966e98/qa-smoke-summary.json)：同一 R2 EXE 两次获得中文可见 `一亩闲` 窗口、960×540、退出码 `0/0`，运行期间及退出后交付目录均保持 4 文件且无写入。
- 两次启动均生成包外 `savegame.json`、`savegame.tmp`、空 `savegame.lock`；主档和暂存档各 1421 bytes、checksum 正确、11 个根字段一致。重启前后存档文本、原始字节、save_id 和根字段均完全一致。
- 结合 R7 的 91 组 Win32 可见窗口输入证据，已覆盖两轮种植、订单/直售、扩建、第三行补种、两次保存退出和重启恢复；阶段 5 通过，v0.1.0 本地交付验收完成。
- 仍需如实保留的边界：同一 Windows 主机的隔离环境，不等同于真人手动试玩或真正干净机器；断电、磁盘耗尽、杀毒软件长期占锁未覆盖。Godot 根证书仓库警告仍存在但未阻断启动、保存或退出。
- 本轮未执行 Git 写操作、删除、发布或密钥相关操作；R2 目录是唯一最终交付对象。

## R7 · 试玩包真实窗口自动化验收通过，进入最终本地交付

- QA 在真实可见 Windows 导出窗口中完成定向 GUI 验收，使用 Win32 SendInput；不是 headless、Godot 内部注入或真人手动试玩。窗口句柄有效，`visible=1`、`foreground=1`，客户端 960×540。
- 真实导出包路径和哈希：EXE `24a683fa06058fe2cc99a98abcd3f5851e6a57eef9281636e7f70b91a1c66e7f`，PCK `424c3b54427b595d0ae05c92720a967f95c5563fafd37f23be3a98519bfd82aa`。
- 结果摘要：[result.json](../build/qa-final-gui-a6718b4a0813/play-222301/result.json)；逐动作证据：[steps.log](../build/qa-final-gui-a6718b4a0813/play-222301/steps.log)。91 组 Windows 键鼠输入完成两轮农务和经营流程。
- 关键路径：第 3 天收获 6 份；订单后 33 金；出售后补种余额 21 金；第 5 天第二轮出售后 51 金；扩建后 15 金、9 格开放；第三行补种 3 格后 `revision=69/day=5/gold=15/seeds=0/unlocked=9`。
- 两次保存退出均为 0，重启前后 11 个根字段和存档字节完全一致（`exact_bytes_equal=True`）。未发现新的 P0/P1。
- v0.1.0 阶段 4 通过，转阶段 5。仍需如实保留的边界：非隔离干净机器、真人手动体验、断电/磁盘耗尽/杀毒软件长期占锁未覆盖；Godot 根证书仓库警告未影响本轮结果。

## R6 · 试玩验收 GUI 输入缺口定向复核

- Designer 已只读复核：玩法闭环、经济路线、中文引导和 v0.1.0 范围均成立，未发现 P0/P1/P2；仅有不阻塞的 P3 文案建议。
- QA 的 `TASK-006-PLAY-R5` 已证明导出包在全新隔离 APPDATA 中两次启动退出码 0，生成并复读 `savegame.json/.tmp/.lock`，初始字段正确且重启文本一致；结果见 `build/qa-final-5a3444d8bee8/qa-final-summary.json`。
- 当前唯一验收缺口：真实可见窗口未获得有效进程句柄，PLAY/INPUT、两轮人工操作、订单或直售、扩建后继续种植尚未覆盖。不得用 headless、注入式契约或截图合成冒充人工试玩。
- 已退回 `TASK-006-PLAY-R5-GUI-FOLLOWUP`，只做一次定向 GUI 检查；若环境仍无法提供可见窗口，保留外部阻塞证据并明确不宣布 v0.1.0 最终验收。无需重跑已通过的完整套件。

## R5 · 里程碑统一回归通过，进入试玩包独立验收

- QA 以 Release fresh 为源派生 [qa-independent-fresh-da59e43886ad](../build/qa-independent-fresh-da59e43886ad/)，允许文件 44/44、缺失 0、SHA 不一致 0，未改生产代码、状态夹具、工程配置或玩家存档。
- 独立统一回归结果：状态 `1665/0`，QA 状态 `664/0`，客户端契约 `21/0`，原生 Windows I/O `31/0`；覆盖坏主/好备、恢复后提交、`.tmp` 候选、未来版本、`write_blocked`、`saved_degraded`、锁冲突与释放后重入。
- 两条经济路线、两轮生长、订单、直售和扩建由 QA 回归覆盖；960×540、1280×720、1920×1080 窗口截图均 `18/18`。
- 导出包：EXE 104,403,968 bytes，SHA-256 `24a683fa06058fe2cc99a98abcd3f5851e6a57eef9281636e7f70b91a1c66e7f`；PCK 148,092 bytes，SHA-256 `424c3b54427b595d0ae05c92720a967f95c5563fafd37f23be3a98519bfd82aa`；PCK 禁入路径 0。
- 全新隔离 APPDATA 启动两次均退出码 0，生成并复读 `savegame.json/.tmp/.lock`；初始 JSON 为 `save_version=1`、`state_revision=0`、第 1 天、0 金币、6 粒种子、6 格开放。阶段 3 P0/P1 未复现，转阶段 4。
- 未覆盖/不等同最终验收：断电/强制终止、磁盘耗尽、杀毒软件长期占锁、完整人工 OS 鼠标试玩和真实干净机器；Godot 仍有根证书仓库警告但未影响退出码与存档。

## R4 · 批量开发完成，进入里程碑统一回归

- 用户已确认采用“先完成一个完整版本，再统一测试”的节奏。开发小改动只做必要轻量解析/编译或高风险定向自检；不重复执行完整状态、客户端、I/O、截图和导出套件。里程碑完成后由 QA 一次性回归，P0/P1 修复只做受影响定向复测并回到该批次。
- TASK-006A fresh 集成已交付：`build/isolated/fresh-20261225-210745-d28dc473` 使用 Godot `4.8.stable.official.6b1d9928d`，headless、状态探针 7/7、客户端探针 10/10、Windows x86_64 导出和 PCK 白名单均通过。包为 `An-Acre-of-Ease-v0.1.0-win64.exe`，SHA-256 `24a683fa06058fe2cc99a98abcd3f5851e6a57eef9281636e7f70b91a1c66e7f`。
- 导出程序在两个全新隔离 APPDATA 中启动并退出，生成 `savegame.json/.tmp/.lock`；这证明启动和首次保存路径可写，不代替 QA 对两轮玩法、真实保存恢复和干净机的统一回归。
- 阶段 2 已满足“生产集成、fresh 副本和开发包齐备”条件，当前转入阶段 3 `TASK-006-QA-MILESTONE-R4`；QA 仍须独立覆盖 CORE/RULE/SAVE/INPUT/ECONOMY/BUILD，并明确 P0/P1 与未覆盖风险。

## R3 · 原生保存与可用编辑器

- 总控核实 [D-017](DECISIONS.md) 的官方原生保存绑定和 Windows 实现。System 按该决定替换原计划，允许保留固定暂存、独立空锁；仅允许已验证路径，关闭后复读，每次只更新有效备份。不可将文件存在当作占锁。QA 需验证同进程/跨进程竞争、故障后重启、保留上份进度和人工确认恢复；未宣称通过。
- 已由总控核对 `build/release-tools/Godot_v4.8-stable_win64.exe.zip` SHA-256 为 `a7e86c1dcbf8a1846f5f26c3d35a2bdd222459b5fc74c52f13f4422941e38001`，两个解压文件均与 ZIP 条目相符。`build/release-tools/editor-4.8-stable/Godot_v4.8-stable_win64_console.exe --headless --version` 输出 `4.8.stable.official.6b1d9928d`。只从白名单新副本测试，项目名与日志隔离，玩家存档禁止使用。版本通过不等于导出通过。

## R2 · 已回收的审查

- Designer（TASK-CTX-005）在 R1 独立复读成功，核对三份修订、版本、阶段、人员、边界及下一步。不是强制清空上下文的测试。交单路线金币 `33→21→51→15→3`，直售 `30→18→48→12→0`；扩建后第三行需先锄地。引导按进度建议：先选锄头点前两行，再播种；每天浇水再结束今天，两次可收；交单或直售后再补种一轮。
- 已收 Client（群 #149）、QA（群 #192）初版只读报告。BUG-T003-QA-001/002/004 分别对应 SAVE-01/02/03；BUG-T003-QA-003 由总控明确动作版本不进存档，字段格式不变。System 正返修，QA 独立复测前禁真实存档联调。
- Release（群 #196）已核对官方资产摘要，未等于下载校验。R1 快照已发布，已重新分派工具准备任务。后续临时 `updating` 不取消已获授权、边界未变的在途作业；开新写入前重新读 `ready`，不要因为旧消息重派下载。

当前工作见 [快照](CONTEXT.md)，写入归属见 [协作规则](../AGENTS.md)，验收见 [任务](TASKS.md)。旧报告仅作来源，不作为最新放行结论。正式进度由总控核对实物后同步，任何人发现冲突只暂停受影响的部分。

## R1 · 从状态初版交给并行实现与复核

| 来源 → 接手 | 已有证据 / 需做的事 | 交付结果 |
|---|---|---|
| Release → Client、QA | [工程](../project.godot) 声明 960×540、11 个输入动作、`res://game/scenes/Main.tscn`；[导出预设](../export_presets.cfg) 为 Windows Desktop x86_64。 | 仅静态检查；Release 准备隔离工具与导出。 |
| System → Client | [状态服务](../game/scripts/state/state_service.gd) 提供 `start()`、`get_rules()`、`get_snapshot()`、`new_action_id()`、`submit_action(request)`、`save_game()`、`load_game()`、`confirm_temporary_recovery(checksum)`。全程用同一个服务，串行提交，不直接读写存档。 | 基础接口可用来编写界面；真实 I/O 等 SAVE-01/02 复核。 |
| Client → System、QA | [发现的存档问题](ISSUES.md) SAVE-01..03。初版审查只读；QA 区分新旧代码，另跑返修版。 | 不用初版静态结果替代故障重启测试。 |
| System → QA | [初版状态夹具](../tests/fixtures/state/run_state_tests.gd)、[内存替身](../tests/fixtures/state/memory_files.gd) 和两份 JSON 样本。 | 在隔离副本执行 `godot --headless --path <隔离工程> --script res://tests/fixtures/state/run_state_tests.gd`，核对退出码和错误输出，再以单独测试目录核实真实 I/O。 |
| Master → Designer | 仅使用当前文档回答版本、上下文修订、阶段、权限、风险和下一项检查。 | 独立复读、核算两轮收益、检验新手引导；不改文件。 |

### 界面约定

- Client 约定给 QA 的隔离入口：在实例加入场景树**之前**注入 `set_state_service(Service.new(Store.new(Memory.new())))`，通过 `is_busy()`、`current_snapshot()`、`current_panel()` 和 `operation_finished` 观察结果。须核实实际实现后使用，生产包不带测试后门。

- 鼠标左键操作地块；1–4 锄、种、浇、收；方向键选格，Enter 确认，Esc 返回或暂停。交易和结束今天须有明确按钮。面板、保存中与连点不得穿透或重复结算。
- `accepted`、`action_id`、`state_revision`、`error_code`、`snapshot`、`status` 以 [状态协议](STATE.md) 为准。`STALE_REVISION` 刷新不重放；启动失败可能无快照，不初始化可操作农场。`temporary_available` 只在玩家确认相应摘要后恢复；`recovered_backup`、`recovered_temporary` 必须告知玩家。
- `saved_degraded` 表示已落盘但有风险，展示实际快照与告警；`commit_uncertain` 禁止当作成功或可重试失败。只要 `write_blocked=true` 就禁写，关闭也不得覆盖。此处约定是返修目标，须实测。

<a id="assets"></a>
## 冻结资源 ID 表

Art 负责 `res://assets/placeholders/ph_<ID>.png` 与 `manifest.md`，Client 按相同 ID 映射。原创占位，RGBA，Nearest；不复制系统字体。共 26 张，内部逻辑名称不写入存档。

| 像素尺寸 | ID | 用法 |
|---|---|---|
| 480×270 | `scene` | 比例放大，画面基准 960×540，田心约 (292,248)，右侧手账，底部工具栏。 |
| 64×64 | `grass`、`border`、`soil_untilled`、`soil_tilled`、`soil_watered` | 草地、边界和三种土壤外观；湿润只由当天浇水标志决定。 |
| 64×64 | `selection`、`locked`、`radish_stage_00`、`radish_stage_01`、`radish_stage_02` | 透明叠加。按 `growth_days` 显示播种、幼苗和成熟。 |
| 32×32 | `tool_till`、`tool_plant`、`tool_water`、`tool_harvest`、`fx_till`、`fx_plant`、`fx_water`、`fx_harvest` | 工具及成功反馈。 |
| 32×32 | `coin`、`seed`、`radish`、`order`、`expansion`、`shop`、`day` | HUD、手账和面板。 |

## 交付时的最少信息

`TASK-ID / 负责人 / v0.1.0 / 起止 context_revision / 实际修改范围 / 验证方式与结果 / 未验证项或问题 ID / 接手人和下一项检查`。工具输出只记必要摘要，敏感数据、私人对话、密钥不入档。即使修订号相同，也要核对文件所有权及证据对应的版本。
