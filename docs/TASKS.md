# v0.2.0 任务清单（含 v0.1.0 历史任务）

> 任务必须先冻结依赖和目录边界，再实现。未获用户授权不得执行 Git 写操作、发布操作或删除文件。完整回归按版本里程碑集中执行；未来若获得 Git 写入授权，保留本地提交原始粒度，禁止 squash 或合并多个提交。

## 接手入口

开工和交付前核对 [项目快照](CONTEXT.md) 的 `context_revision`、[交接](HANDOFF.md) 和 [问题](ISSUES.md)。本表描述任务、依赖和证据类型；进度以快照索引的记录为准。总控负责接收、复核和派修，不以「已分派」代替「验收完成」。

## 已登记的工作

| TASK-ID | 负责人 | 状态 | 目标 |
|---|---|---|---|
| TASK-001 | YiMuXian-Master | 已完成 | 决策冻结并建立六份项目文档基线 |
| TASK-001-DESIGN-REVIEW | YiMuXian-Designer | 已完成 | 审查玩法和经济可达性 |
| TASK-001-SYSTEM-REVIEW | YiMuXian-System | 已完成 | 审查状态、动作和存档协议 |
| TASK-001-CLIENT-REVIEW | YiMuXian-Client | 已完成 | 审查场景、输入、UI 和状态边界 |
| TASK-001-ART-REVIEW | YiMuXian-Art | 已完成 | 审查占位资源和 64×64 美术基线 |
| TASK-001-QA-REVIEW | YiMuXian-QA | 已完成 | 审查验收、回归和发布阻断条件 |
| TASK-001-RELEASE-VERSION | YiMuXian-Release | 已完成 | 核实 Godot 4.8-stable 和 Export Templates |
| TASK-001-MASTER | YiMuXian-Master | 已完成 | 写入并检查 `AGENTS.md` 与五份 `docs/*.md` |
| TASK-002 | YiMuXian-Release | 静态完成，工具验证见快照 | Godot 工程配置、导出预设、InputMap 和目录骨架 |
| TASK-002-QA-CONFIG-CHECK | YiMuXian-QA | 已完成 | 只读复核工程配置和范围边界 |
| TASK-002-CLIENT-CONFIG-CHECK | YiMuXian-Client | 已完成 | 只读复核 InputMap 和主场景接口 |
| TASK-CTX-001 | YiMuXian-Master | 见快照 | 维护三份共享文档、唯一恢复入口 |
| TASK-CTX-002 | YiMuXian-Master | 见快照 | 消除规则、路线与进度记录冲突 |
| TASK-CTX-003 | YiMuXian-Master | 见快照 | 同步群公告和开工、交付复读规则 |
| TASK-CTX-004 | YiMuXian-Master | 见快照 | 登记交接、冲突与版本核对 |
| TASK-CTX-005 | YiMuXian-Designer | 见快照 | 仅读文档，独立复述修订号、版本、阶段、阻塞、权限及下一步 |
| TASK-002-TOOLS | YiMuXian-Release | 已完成（阶段 2 集成证据） | 官方便携工具链、哈希与隔离构建入口 |
| TASK-003-SYSTEM-STATE | YiMuXian-System | 已完成实现，待里程碑回归 | 状态实现及夹具，审查不代替实测 |
| TASK-003-CLIENT-STATE-REVIEW | YiMuXian-Client | 已提交只读意见 | 发现备份覆盖与返回结果漂移，见问题清单 |
| TASK-003-QA-STATE-REVIEW | YiMuXian-QA | 已提交只读意见 | 001/002/004 交 System 修复；003 仅澄清协议文字，返修另测 |
| TASK-003-SAVE-FIX | YiMuXian-System | 已完成实现，待 QA 独立关闭 | 修复 SAVE-01..03，补备份恢复、异常提交与重启夹具 |
| TASK-003-QA-PREP | YiMuXian-QA | 见快照 | 并行编写 `tests/qa/` 独立内存场景回归入口及 `docs/test/` 清单，禁止改 System 夹具，执行另测 |
| TASK-004-CLIENT-LOOP | YiMuXian-Client | 已完成实现，待 QA 独立回归 | 中文可玩场景、输入、交易和异常提示 |
| TASK-005-ART-PLACEHOLDER | YiMuXian-Art | 已完成资源，待包内回归 | 原创像素 PNG 和清单 |
| TASK-006A-FRESH-BUILD | YiMuXian-Release | 已完成（fresh 开发包） | 白名单 fresh 工程、headless、Windows x86_64 开发包和启动落盘证据 |
| TASK-006-QA-MILESTONE-R4 | YiMuXian-QA | 已完成（独立回归，P0/P1=0） | 里程碑统一回归：CORE/RULE/SAVE/INPUT/ECONOMY/BUILD |
| TASK-007-RELEASE-BUILD | YiMuXian-Release | 已完成（R8 R2 最终包） | 导出包独立启动、清单、哈希和新目录保存检查 |
| TASK-006-PLAY-R5 | YiMuXian-QA | 已完成：真实窗口自动化通过，P0/P1=0 | 最终试玩包路径、启动、两轮玩法、交易、扩建、落盘和恢复 |
| TASK-006-PLAY-R5-GUI-FOLLOWUP | YiMuXian-QA | 已完成：91 组 Win32 输入、两次重启通过 | 真实可见窗口、两轮操作和输入路径；不重跑完整套件 |
| TASK-006-DESIGN-R5 | YiMuXian-Designer | 已完成只读复核，无 P0/P1/P2 | 只读复核新手引导、玩法路径和 v0.1.0 范围 |
| TASK-007-VERIFY | YiMuXian-Release | 已完成（R8 R2 最终本地包） | 最终 Windows x86_64 包、玩法说明、清单和隔离/新目录检查 |
| TASK-007-FINAL-QA-SMOKE-R2 | YiMuXian-QA | 已完成（PASS，P0/P1=0） | R2 包外隔离启动、落盘、重启和清洁目录冒烟 |
| TASK-008-MASTER-ACCEPTANCE | YiMuXian-Master | 已完成（R8，v0.1.0 已验收） | 总控核对最终交付证据并决定 v0.1.0 验收 |

## v0.2.0 已登记任务

| TASK-ID | 负责人 | 状态 | 目标 |
|---|---|---|---|
| TASK-020-DESIGN-FREEZE | YiMuXian-Designer | 完成 | 24×16、80 px、距离/朝向/tile_id 排序 |
| TASK-020-SYSTEM-COMPAT | YiMuXian-System | 完成 | v1 兼容探针 37/0，移动不落盘 |
| TASK-020-ART-V020-PLACEHOLDER | YiMuXian-Art | 完成 | 26 张 v020 原创占位和图集约定 |
| TASK-020-RELEASE-INPUT-BUILD-BASE | YiMuXian-Release | 完成 | 阶段 2 修正 Tab，实际输入映射 11/0 |
| TASK-021-CLIENT-WORLD-LOOP | YiMuXian-Client | 完成 | 地图、玩家、碰撞、Camera2D 和邻近交互 |
| TASK-022-V020-INTEGRATION | YiMuXian-Client | 完成 | 串行场景验证两轮、手账、订单、扩建和输入锁 |
| TASK-023-V020-QA-MILESTONE | YiMuXian-QA | 完成 | 隔离回归 674/0、Windows I/O 34/0；窗口实效补证见下 |
| TASK-024-V020-RELEASE-PACKAGE | YiMuXian-Release | 已完成（冻结实物） | 与里程碑 EXE/PCK 一致，说明和 MANIFEST 在内共 4 文件 |
| TASK-024-V020-QA-FINAL-SMOKE | YiMuXian-QA | 已完成（PASS） | 包外启动、落盘、重启字节一致；中文 UI 已见 |
| TASK-024-QA-IO-INPUT | YiMuXian-QA | 已完成（PASS） | 完整 x64 输入、真实农务效果、变更档重启和持续写入监测 |
| TASK-024-RELEASE-SOURCE | YiMuXian-Release | 已完成（PASS） | `tools/` 固化已测配置，默认构建不依赖临时副本，复核最终包 |
| TASK-025-V020-MASTER-ACCEPTANCE | YiMuXian-Master | 已完成（v0.2.0 已验收、已提交并推送） | 汇总证据、同步 R13、按授权逐次提交推送并决定验收 |

### TASK-025 验收证据摘要

- 最终包：4 文件、0 子目录、0 非允许项；EXE/PCK 哈希与 MANIFEST 一致；PCK 完整索引只读解析 155 项，禁入项 0。
- QA 补证：`INPUT_SIZE=40`、`INPUT_ALL_SUCCESS=True`、`FIRST_SAVE_REVISION=3`、`r0c0=tilled/crop/watered`、重启 `exact_bytes=True`、`WATCH_EVENTS=262`、`WATCH_UNEXPECTED=0`、`PACKAGE_CHANGED=False`、`R2_CHANGED=False`。
- Release 补证：两份 `tools/v020/*.in` 模板与阶段 4 实测配置逐字节哈希一致；脚本解析 0 错误，默认无 `-Export` 预检退出码 0；不重打包。
- v0.1 R2 4 文件、0 子目录及 EXE/PCK 哈希不变。v0.2.0 已完成三笔提交并逐个推送；不执行标签、GitHub Release、删除或密钥操作。

### v0.2.0 执行边界

- v0.1 R2 包、Main.tscn 和提交 `925085fe1e6364dad4c8c0fff9780a82977eaf4a` 不得修改或覆盖；v0.2 仅使用隔离副本、APPDATA/TEMP 和构建目录。
- 移动、位置、朝向、Camera、动画帧和当前交互目标是客户端瞬态；不得增加 v1 存档字段或静默迁移。
- 工程配置由 Release 独占，场景和客户端脚本由 Client 独占，资源由 Art 独占，测试由 QA 独占；冲突立即交总控。
- 完整回归在 v0.2.0 里程碑产物齐备后集中执行；定向自检不替代统一回归。

### 本地试玩的执行边界

- TASK-CTX-001 至 004 由总控独占规则与项目文档，依赖已确认的连续推进要求。TASK-CTX-005 由策划独立复读，其他人交付时复读；以上与实现可并行。协议仍唯一归 [STATE.md](STATE.md)，不因交接改变格式。
- TASK-002-TOOLS 允许 Release 独占 `tools/`、工程配置与 `build/release-tools/` 便携缓存；先校验官方清单、编辑器版本及同版模板。构建只复制白名单生产文件；测试副本隔离，不能直接扫描工程根目录，也不得使用玩家存档。各任务实测前登记独立临时输出目录。
- 隔离测试目录登记（R3）：TASK-004-CLIENT-LOOP 由 Client 独占 `build/client-004-<唯一后缀>/`，用于白名单副本、独立项目名、非生产内存输入脚本、日志和游戏 viewport 截图；TASK-003-NATIVE-IO 由 System 独占 `build/system-native-<唯一后缀>/` 做原生文件验证。每轮使用工作区内已核对路径的全新目录，不复用已有数据，不读取玩家档，不将测试文件带入正式包。Client 须在场景加入树前注入内存服务；真实存档联调仍受 SAVE-01/02 复核门槛约束。
- TASK-003-SAVE-FIX 沿用 TASK-003 目录；TASK-003-REGRESSION 由 QA 在 `tests/fixtures/state/` 以外的测试目录和独立副本复核。TASK-004-REVIEW 由总控查场景、截图与协议，未达标回原所有者修复。TASK-006-PLAY 由 Designer 只读核对可玩性；TASK-006-TRIAGE 由总控分派。TASK-007-VERIFY 由 QA 在独立路径核对包和关键交互。测试与发布的证据由总控同步到快照、交接和问题清单。

## 实现任务

### TASK-002-RELEASE-INIT：Godot 工程初始化

- **负责人**：YiMuXian-Release
- **版本**：v0.1.0
- **依赖**：TASK-001 完成；Godot 4.8-stable Standard 与同版本 Export Templates 可用。工程文件初始化不需要 Git 写授权；任何 Git 元数据操作仍须在具体命令前单独确认。
- **允许修改**：`project.godot`、`export_presets.cfg`、`.gitignore`、必要的 `README.md` 和工程目录结构；Release 是 `project.godot`、InputMap、`run/main_scene` 路径、`export_presets.cfg` 和 `.gitignore` 的唯一维护者。
- **禁止修改**：`docs/STATE.md` 的协议字段、`game/scenes/Main.tscn` 内容、游戏业务逻辑、正式美术资源和密钥文件。
- **验收**：工程可被 Godot 4.8-stable 识别；`project.godot` 声明版本号 `v0.1.0`、冻结 InputMap、`run/main_scene=res://game/scenes/Main.tscn` 路径和 Windows Desktop 导出预设；主场景文件存在由 TASK-004 验收；`.godot/`、构建输出、日志和 `.dsh-acl-recovery/` 被忽略；未提交密钥。
- **并行**：工程基础配置完成后可与状态协议实现并行；Client 依据路径声明创建主场景内容。
- **文档更新**：Release 只提供检查结果和工程证据；项目基线文档与三份共享交接记录由 YiMuXian-Master 统一更新。

### TASK-003-SYSTEM-STATE：状态、配置与存档

- **负责人**：YiMuXian-System
- **版本**：v0.1.0
- **依赖**：TASK-001 协议冻结、TASK-002 工程入口。
- **允许修改**：`game/scripts/state/`、`game/data/`、`tests/fixtures/state/`；如需协议变更必须先回报总控。
- **验收**：实现 9 格地图、radish 配置、9 类动作、revision 防重、100 条 FIFO `recent_action_ids`、原子保存、checksum、`.bak` 恢复、未来版本拒绝和错误码；系统测试覆盖 payload 数量边界、非法输入与经济边界。v0.1.0 不验收未定义旧版本迁移。
- **并行**：可与占位资源规划并行；客户端真实联调必须等待可调用接口。
- **文档更新**：协议变更只能由总控同步 `docs/STATE.md`、`docs/DECISIONS.md`、`docs/TASKS.md`。

### TASK-004-CLIENT-LOOP：Godot 客户端最小闭环

- **负责人**：YiMuXian-Client
- **版本**：v0.1.0
- **依赖**：TASK-002、TASK-003；稳定资源 ID 已冻结。
- **允许修改**：`game/scenes/`、`game/scripts/gameplay/`、`game/scripts/ui/`。
- **禁止修改**：状态协议、存档格式、经济配置、正式资源源文件和未授权工程配置。
- **验收**：新局显示 6 开放/3 锁定、0 金币/6 种子；完成锄地至扩建切片；输入不穿透、快速连点不重复结算、revision 冲突刷新状态、保存异常明确提示。
- **并行**：协议冻结后可与 TASK-005 占位资源并行；主场景和 InputMap 修改需由 Release/总控指定唯一维护人。
- **文档更新**：实现边界变化由总控同步 `docs/PROJECT.md`、`docs/TASKS.md`。

### TASK-005-ART-PLACEHOLDER：P0 占位资源

- **负责人**：YiMuXian-Art
- **版本**：v0.1.0
- **依赖**：TASK-001、资源 ID 与客户端导入设置冻结。
- **允许修改**：`assets/placeholders/`；必要的资源清单由总控另行批准。
- **禁止修改**：正式美术目录、游戏状态协议、客户端逻辑和未授权第三方资源。
- **验收**：提供草地/边界、三种土壤视觉状态、选择框、radish `stage_00..02`、四种动作反馈、金币/库存/订单/扩建图标和回退字体；文件带 `ph_`/`TEMP_PLACEHOLDER` 标记，导入后不裁切。
- **并行**：可与客户端后半段并行，但先完成逻辑 ID 对齐。
- **文档更新**：资源清单和导入规则由总控同步 `docs/PROJECT.md`、`docs/ROADMAP.md`、`docs/TASKS.md`。

### TASK-006A-RELEASE-DEV-BUILD：QA 开发构建

- **负责人**：YiMuXian-Release
- **版本**：v0.1.0
- **依赖**：TASK-002、TASK-004、TASK-005；存在可解析的主场景和 Windows Desktop 导出预设。
- **允许修改**：`.github/`、`tools/`、构建输出临时目录；不写入密钥，不修改状态协议。
- **验收**：使用固定 Godot 4.8-stable Standard 和匹配模板生成可供 QA 使用的 Windows x86_64 开发包；记录版本、模板校验、提交/工作区快照（若尚无 Git 则记录文件清单）和产物路径；包能启动到主场景。该构建不是发布候选。
- **并行**：只能在 TASK-004 主场景和 TASK-005 P0 占位资源完成后执行；不得与最终发布构建混淆。
- **文档更新**：Release 只返回构建证据；总控统一更新 `docs/ROADMAP.md`、`docs/TASKS.md`、`docs/DECISIONS.md`。

### TASK-006-QA-SMOKE：核心冒烟与回归

- **负责人**：YiMuXian-QA
- **版本**：v0.1.0
- **依赖**：TASK-003、TASK-004、TASK-005、TASK-006A；使用可追溯的 Windows 开发包。
- **允许修改**：`tests/`、`docs/test/`、`docs/bug-reports/`。
- **验收**：`CORE + RULE + SAVE + INPUT + ECONOMY` 通过；两条经济路线均可扩建；关键动作存读档一致；验证 v1 存档损坏恢复、未知字段和未来版本拒绝，不验证未定义旧版本迁移；P0/P1 为 0；缺陷带复现步骤、日志、截图或存档样本。
- **并行**：可先写测试计划；实际执行等待 TASK-006A。修复后必须按回归范围重跑。
- **文档更新**：QA 写测试文档和缺陷记录；门槛与任务状态由总控同步 `docs/ROADMAP.md`、`docs/TASKS.md`。

### TASK-007-RELEASE-BUILD：Windows 构建与干净环境检查

- **负责人**：YiMuXian-Release
- **版本**：v0.1.0
- **依赖**：TASK-006 无 P0/P1；Godot 4.8-stable Standard 和匹配模板已校验。
- **允许修改**：`.github/`、`tools/`、构建输出临时目录、发布文档；不写入密钥。
- **验收**：固定版本 headless 检查通过；Windows Desktop x86_64 最终导出成功；在干净环境启动到主场景并验证保存路径可写；产物为 Artifact，不进入 Git；本任务单独负责 `BUILD` 验收。
- **并行**：CI 规划可提前；正式构建必须等待 QA 门槛。
- **文档更新**：Release 只返回构建证据和发布建议；总控统一更新 `docs/ROADMAP.md`、`docs/DECISIONS.md`、`docs/TASKS.md`；`CHANGELOG.md` 若创建由 Release 维护。

### TASK-008-MASTER-ACCEPTANCE：v0.1.0 总控验收

- **负责人**：YiMuXian-Master
- **版本**：v0.1.0
- **依赖**：TASK-006、TASK-007 完成且无未决协议冲突。
- **允许修改**：六份项目基线文档、三份交接记录和经用户确认的验收/发布说明。
- **验收**：总控核对测试证据、构建产物、版本号、范围和文档；只有全部通过才能宣布 v0.1.0 验收完成。
- **并行**：不可与最终验收并行；问题修复需回到对应负责人。
- **文档更新**：`docs/ROADMAP.md`、`docs/TASKS.md`、`docs/DECISIONS.md`、`CHANGELOG.md`。

## Git 与发布授权边界

v0.1.0 已提交并推送。按 D-021，完成的版本由总控核对用户授权、逐个提交并按顺序推送；不 squash、不 rebase、不合并提交。版本授权不包含打标签或发布；后续清理按确认清单单独执行。任何 Agent 不得读取或提交 `密钥.txt`。
