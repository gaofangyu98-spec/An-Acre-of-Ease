# 《一亩闲》交接记录

context_revision: 13

## R13 · v0.2.0 阶段 5：已验收、已提交并逐个推送

- **版本结论**：v0.2.0 阶段 5 已通过，总控宣布版本验收完成。用户确认后按原始粒度完成三笔本地提交并按顺序推送到 `origin/main`；未 squash、未 rebase、未合并、未打标签、未发布、未删除。
- **提交顺序**：`069201d8bc7560ab085c3f25760c3e6b5360abd7` `feat(v0.2.0): add explorable farm world` → `152a30c62ac5bc954fa5cd787d3c9e05337925fe` `test(v0.2.0): add isolated QA and reproducible build` → 本 R13 文档收口提交。前两笔已确认 `HEAD=origin/main`，第三笔随后按同一顺序推送。
- **范围**：第一笔包含 WorldMain、客户端地图/移动/交互脚本和 26 张 v0.2 占位资源；第二笔包含 QA 隔离回归/窗口审计脚本、测试说明、源码配置模板和隔离构建脚本。构建产物、日志和隔离证据未入 Git。

## R12 · v0.2.0 阶段 5：总控验收证据齐全，待 Git 收口（历史）

- **阶段结论**：阶段 1–5 的实现、统一回归、最终包独立冒烟、真实输入补证、持续写入监测和源码可复建性核对均已通过；P0/P1/P2/P3 产品缺陷为 0。总控已具备按用户授权提交/推送 v0.2.0 的条件，Git 写入尚未执行。
- **冻结实物**：[第二版目录](../build/release-v0.2.0-20261226-033232-01ad28d0/) 只含 EXE、PCK、中文说明、[MANIFEST](../build/release-v0.2.0-20261226-033232-01ad28d0/MANIFEST-SHA256.txt)：递归 4 文件、0 子目录、0 非允许文件。EXE 104403968 字节，SHA-256 `64c896673d56d7a124628ba8ce5a9db615c096891317eb151e7c5ebe0ab340fd`；PCK 215976 字节，SHA-256 `3ec0b6dae50a9a16f979a73793030f545e030c1b737e813eb66c8d077b6fd20b`。与阶段 4 里程碑二进制一致，禁止重打包或向包内写入测试结果。
- **PCK 只读复核**：总控解析非加密 GDPC v4 索引 `entries=155, unique=155, forbidden=0, unexpected=0, indexEnd=215976`；未改动 PCK。MANIFEST 的封包时刻 `pck_internal_resource_scan=not_run` 保持原样，不被事后检查改写。
- **TASK-024-V020-QA-FINAL-SMOKE**：[QA 汇总](../build/isolated/v020-final-qa-20261226-035400-fefb3211/TASK-024-final-smoke-summary.json) 已证明最终包两次可见窗口启动、退出码 0/0、初始三槽存档落盘、11 个根字段和原始字节一致；三种窗口原图及中文游戏内 UI 已保存。OS 标题栏空值不被当作中文标题证据。
- **TASK-024-QA-IO-INPUT**：[审计摘要](../build/isolated/v020-final-audit-e83e01935ac5/TASK-024-QA-IO-INPUT-summary.json)、[输入记录](../build/isolated/v020-final-audit-e83e01935ac5/input-sendinput-records.json)、[重启对比](../build/isolated/v020-final-audit-e83e01935ac5/restart-compare.json)、[持续监测事件](../build/isolated/v020-final-audit-e83e01935ac5/write-monitor-events.json) 已通过：完整 x64 `INPUT` 大小 40；9 个 keydown/keyup 均 `SendInput=1`，每次前台 PID 等于本次游戏 PID；`r0c0` 已锄地、播种、浇水，`seed_radish=5`、`state_revision=3`。第二次启动后存档 1673 bytes，SHA-256 `14186f01913cdf0586155fee7ca5aa015f136b5ea169c67f596f094ae107b425`，文本/字节、11 根字段、save_id、checksum、revision 均一致；退出码 0/0。
- **写入范围**：持续监测记录 262 个文件系统事件、145 个唯一路径变化，`unexpected_event_count=0`，最终包和 v0.1 R2 指纹均未变化。监测覆盖项目根递归范围并分类最终包、R2、审计隔离区及隔离容器元数据；不能扩展为整机零写入结论。存档、日志、shader cache 均位于专用隔离运行区。
- **TASK-024-RELEASE-SOURCE**：[源码配置模板](../tools/v020/project.godot.in) 与 [导出模板](../tools/v020/export_presets.cfg.in) 已入库路径；默认 [隔离构建脚本](../tools/build-v020-isolated.ps1) 不再依赖 `build/isolated/v020-release-tabfix-*`。两份模板分别与阶段 4 实测配置 SHA-256 完全一致：`9CAFA521DD30B476AFA824F4C2BB5742127DBD84E94BCBA2B678C730F0C3FC9A`、`8A206E2B6C6149C8285F872DB94E4B869A4A0FAF17E2734434C973693C26B704`；PowerShell 解析 0 错误，默认无 `-Export` 预检退出码 0。
- **R2 基线**：[v0.1 R2](../build/release-v0.1.0-r2-20261225-225327-be32f2e5/) 仍为 4 文件、0 子目录，EXE/PCK SHA-256 `24a683fa06058fe2cc99a98abcd3f5851e6a57eef9281636e7f70b91a1c66e7f` / `424c3b54427b595d0ae05c92720a967f95c5563fafd37f23be3a98519bfd82aa`，总控复核 `R2_CHANGED=False`。
- **已知边界**：自动化可见窗口不等同真人手动试玩；同一 Windows 主机的隔离环境不等同真正干净机器；断电、磁盘耗尽、杀毒软件长期占锁未覆盖；Godot 根证书仓库警告仍是已知非阻断环境边界。

## R11 · v0.2.0 阶段 5：最终包复核，尚未放行（历史）

- **冻结实物**：[第二版目录](../build/release-v0.2.0-20261226-033232-01ad28d0/) 只含 EXE、PCK、中文说明、[MANIFEST](../build/release-v0.2.0-20261226-033232-01ad28d0/MANIFEST-SHA256.txt)。EXE 104403968 字节 `64c896673d56d7a124628ba8ce5a9db615c096891317eb151e7c5ebe0ab340fd`；PCK 215976 字节 `3ec0b6dae50a9a16f979a73793030f545e030c1b737e813eb66c8d077b6fd20b`；与阶段 4 对应。README、MANIFEST 的状态说明是封包时刻记录。禁止以旧开发包替换或往包内写入测试结果。
- **TASK-020/021**：26 张[原创资源](../assets/placeholders/v020/manifest.md)、内存兼容 37/0、客户端 52/0、网格 25/0、[场景监测 56/0](../build/isolated/v020-system-review-2b2c7e743ac1/scene-03/logs/world-review.log)。方向键与 WASD 归一化 160 px/s；80 px 含边界，按距离平方、前/侧/后、tile_id 排序。锁地只提示；E/空格按下沿，鼠标仅转向辅助。Tab 已修正为 KEY_TAB 4194306，输入探针 11/0。
- **TASK-022/023**：串行键盘模拟两轮、订单、买卖、扩建、九格可达，独立位移 24/0；QA 准备 645/0。正式[统一回归摘要](../build/isolated/v020-qa-milestone-c309c68f2f8f/.v020-milestone-output-20261226-030028-67d2f9446f38/v020-milestone-summary.json) 对应场景 674/0、Windows I/O 34/0。System 覆盖旧档、备份、暂存确认、未来版本及跨进程互斥。完整经济路线是场景自动化，不是可见窗口手动试玩。
- **TASK-024**：[QA 汇总](../build/isolated/v020-final-qa-20261226-035400-fefb3211/TASK-024-final-smoke-summary.json)、[重启对比](../build/isolated/v020-final-qa-20261226-035400-fefb3211/run-01/final-restart-compare.json)、[实际 SaveCodec 日志](../build/isolated/v020-final-qa-20261226-035400-fefb3211/codec-runtime-latest/APPDATA/Godot/app_userdata/一亩闲/logs/godot.log)、[960×540 原图](../build/isolated/v020-final-qa-20261226-035400-fefb3211/run-01/world-960x540.png)。两次退出 0/0，初始档 1421 字节，11 键、save_id、checksum、revision=0 和字节相同；v0.1 R2 文件数及全部四个哈希与基线一致。标题栏空值不代替中文 UI 的截图证据。
- **TASK-024-QA-IO-INPUT**：QA 仅改 `tests/qa/`、`docs/test/` 和全新 `build/isolated/v020-final-audit-<唯一后缀>/`。只补同一最终 EXE 的可见窗口按键结果、变更档重启及写入监测，保留原记录。写入仅限隔离区；按实际监测范围报告。更新 QA 文档中的构建入口，不依赖已过期的临时目录。
- **TASK-024-RELEASE-SOURCE**：Release 仅改 `tools/` 及独占全新隔离证据目录。保留根工程，固化经实测的配置并使构建默认不依赖历史副本；复核与里程碑及 R2 的关系。只做源配置与脚本核对，不改包、不重新导出。可与 QA 并行。
- **TASK-025**：总控收齐补证后复核白名单、文档与推送。Git、清理和放行均不由专业成员执行。清理必须保护两个交付包、有效证据、唯一源码和工具链。

## R10 · v0.2.0 契约冻结与工程基础启动（历史）

- v0.1.0 已完成总控验收，并以提交 `925085fe1e6364dad4c8c0fff9780a82977eaf4a` 推送到 `origin/main`；R2 最终包保持独立且不受 v0.2.0 修改影响。
- v0.2.0 目标冻结为单张 24×16、1536×1024 px 俯视角地图；出生点 `(8,7)`、面朝右；农田逻辑 ID 映射到 `(10,7),(12,7),(14,7)`、`(10,8),(12,8),(14,8)`、`(10,9),(12,9),(14,9)`；移动速度建议 160 px/s，初始交互半径 80 px。
- v0.2.0 保持 v1 存档 11 个根字段、`save_version=1`、checksum、三槽路径和现有动作；位置、朝向、碰撞、Camera、动画帧和当前目标均为客户端瞬态，不写存档。移动不增加 `state_revision`，不触发保存。
- 阶段 1 已分派：Designer 冻结地图/交互契约；System 建立 v1 兼容夹具入口；Art 制作 `assets/placeholders/v020/` 占位资源；Release 准备独立 InputMap、WorldMain 路径和 v0.2 导出预设。四项可并行，禁止改 v0.1 R2。
- v0.2.0 只在 `build/isolated/v020-<唯一后缀>/` 和包外隔离 APPDATA/TEMP 中运行；不加入钓鱼、采集、NPC、多地图、多作物、天气、体力、正式美术或房屋室内。
- 当前 R10 快照已由总控复核并发布 `ready`，允许阶段 1 的既定任务开始写入各自独占目录；四项报告收齐后再由总控复核阶段 1 是否通过。未经统一回归不得宣称 v0.2.0 可玩或验收。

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
