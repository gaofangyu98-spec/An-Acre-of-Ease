# 《一亩闲》Agent 协作规则

## 项目基线

- 项目名：《一亩闲》
- 类型：Godot 4 的 2D 单机休闲种田经营
- 当前版本：v0.2.0（已验收、提交并推送；v0.1.0 已验收并冻结）
- 当前阶段与验证范围：只读 [项目快照](docs/CONTEXT.md)，不在规则文件重复维护动态进度。
- 恢复入口：[交接](docs/HANDOFF.md) · [问题](docs/ISSUES.md) · [任务](docs/TASKS.md) · [项目](docs/PROJECT.md) · [路线](docs/ROADMAP.md) · [状态协议](docs/STATE.md) · [决策](docs/DECISIONS.md)
- 远程仓库：`https://github.com/gaofangyu98-spec/An-Acre-of-Ease`

## 总控与权限

1. `YiMuXian-Master` 是唯一总控，负责拆分 TASK-ID、分配任务、处理依赖、合并方案和宣布验收完成。
2. 其他 Agent 只有在被明确分派、被用户 @ 或任务明确属于其职责时才能工作。
3. 当前只有总控可以写入本文件和 `docs/*.md` 项目基线文档；专业 Agent 的审查结果先返回总控，不直接改文档。
4. 任何 Agent 都不得覆盖其他 Agent 正在修改的文件。发现文件冲突、协议变化或范围扩大时，立即报告总控。
5. 项目长期状态以本地项目文档和 GitHub 中已确认的内容为准，不以聊天中的未落盘提案为准。

## v0.1.0 范围硬边界

必须实现并验收：

- 固定视角、直接操作地块的单机农场。
- 单一作物 `radish`。
- 初始 3×3 网格中前两行 6 格开放；一次扩建后 9 格全部开放。
- 初始 0 金币、6 粒 `seed_radish`。
- 锄地、播种、浇水、显式结束今天、生长、收获、购买种子、出售、完成一个订单、一次扩建。
- 显式 `advance_day(1)`；不按现实时间、不离线生长、不离线收益。
- `state_revision` 与 `expected_revision` 防止过期和重复状态请求。
- `savegame.json`、`savegame.bak`、`savegame.tmp` 的校验、备份和原子替换。
- Windows Desktop x86_64 导出和干净环境启动检查。

明确不做：联机、战斗、复杂剧情、多地图、动物、天气玩法、多作物、随机订单、角色自由移动、正式美术资源和其他平台发布。

## v0.2.0 范围硬边界

当前 v0.2.0 只实现轻量俯视角 2D 农场地图原型：单张 24×16 地图、可移动小人、WASD/方向键、边界/基础碰撞、Camera2D 跟随、一小块地图农田、靠近土地按 E/空格交互，并复用现有锄地/播种/浇水/收获、经济、订单、扩建和 v1 存档。

明确不做：钓鱼、采集、NPC、商店扩展、新商品、装饰系统、房屋室内、多地图、多作物、天气、体力、正式美术、位置/朝向持久化和 v1 存档迁移。v0.1.0 的 Main.tscn、固定九宫格 UI、R2 最终包和已推送提交保持可复现，不被 v0.2.0 覆盖。

## 版本与工具链

- 固定 Godot `4.8-stable` Standard（GDScript）和 Windows x86_64。
- 本地编辑器与 Export Templates 必须完全同版本；CI 禁止使用 `latest` 或浮动版本。
- Godot 官方下载与文档链接记录在 `docs/DECISIONS.md`。
- 构建产物进入 CI Artifact 或明确的临时输出目录，不提交到仓库。

## 目录所有权

| Agent | 允许修改目录或文件 | 说明 |
|---|---|---|
| YiMuXian-Master | `AGENTS.md`、`docs/PROJECT.md`、`docs/ROADMAP.md`、`docs/STATE.md`、`docs/TASKS.md`、`docs/DECISIONS.md`、`docs/CONTEXT.md`、`docs/HANDOFF.md`、`docs/ISSUES.md` | 项目规则、协议、任务、快照及交接的唯一维护者 |
| YiMuXian-System | `game/scripts/state/`、`game/data/`、`tests/fixtures/state/` | 状态服务、配置和存档夹具；不得直接改客户端 UI |
| YiMuXian-Client | `game/scenes/`、`game/scripts/gameplay/`、`game/scripts/ui/` | 场景、交互和 UI；不得直接改状态协议或存档格式 |
| YiMuXian-Art | `assets/placeholders/`、后续获批的 `assets/art/`、`assets/audio/`、`assets/fonts/` | v0.1.0 只制作占位资源；正式美术后置 |
| YiMuXian-QA | `tests/`、`docs/test/`、`docs/bug-reports/` | 测试、测试数据和缺陷记录；不改生产代码 |
| YiMuXian-Release | `project.godot`、`export_presets.cfg`、`.github/`、`tools/`、`.gitignore`、`README.md`、`CHANGELOG.md` | 工程配置、构建和发布；不得绕过总控修改玩法协议 |

共享工程配置只能由一个负责人修改。Release 是 `project.godot`、`export_presets.cfg` 和 `.gitignore` 的唯一维护者，负责 InputMap、`run/main_scene` 路径声明和导出预设；Client 负责 `game/scenes/Main.tscn` 及其场景内容。TASK-002 可以先声明主场景路径，但在 TASK-004 完成前不把场景文件存在作为工程初始化验收项。

## Git、安全与审批

- 未得到用户针对当前操作的明确授权，不执行 `git init`、远程绑定、commit、push、merge、reset、checkout、删除文件或创建发布标签。
- 用户已授权按已完成版本执行 Git 提交和推送；每个版本保留本地原始提交粒度，禁止 squash/rebase；标签、GitHub Release、删除和其他未明确操作仍需单独确认。
- 不读取、打印、复制或提交本地密钥文件（包括 `密钥.txt`）；密钥不写入项目文档、日志或构建产物。
- 按 D-021 由总控核对已完成版本的提交清单，远端按原顺序保留本地各个提交；其他成员不执行 Git 写操作。
- 不把 `.godot/`、构建输出、日志、临时文件或 `.dsh-acl-recovery/` 纳入版本控制。
- 修改或删除文件前必须确认目标路径和当前任务允许的目录；不得用删除代替修复。

## 接手、压缩或中断后恢复

1. 每次开工、会话压缩或换段后、交付前，先读本文件及 `docs/CONTEXT.md`，再读 `docs/HANDOFF.md`、`docs/ISSUES.md` 中与本 TASK 有关的条目；按需查 `docs/TASKS.md` 和协议。群聊或私聊不能代替授权过的文档。不要把会话内容整段写进共享文件。
2. 核对三份记录的 `context_revision` 相同且快照为 `ready`；工作中若修订变化，仅复核有关改动。`updating` 或版本冲突时不得凭旧指令开新写操作。总控中断后负责从群目标、已派任务、交付文件和必要的原始消息恢复未完成的同步，复核后最后发布 `ready`。该修订号与游戏存档的 `state_revision` 无关。
3. 查看当前群目标、人员工作状态、已有文件与本人的未收取作业。核对 Git 分支、状态和近期提交；没有 Git 元数据时记录事实，不初始化。任务正在运行不重派，写入结果不明先查实物，不重复构建或结算。冲突只阻塞受影响的步骤，重大风险报总控。
4. 若群或成员丢失任务上下文，总控按 TASK-ID 找到最近交接及产物，先确认原执行者已停止，再发「剩余工作、只写目录、已验证项、未验证项、验收」的短交接；不要求用户重述。P0/P1 先返修再独立复测。当前目标连续推进至可玩，不逐步问用户，授权外操作不执行。
5. 总控在关键决策、阶段、阻塞或任务归属变更时同步三份记录，按 [D-013](docs/DECISIONS.md) 先标记更新、最后发布快照。团队只汇报短结论和证据位置，报告注明起止上下文修订。可用的测试环境必须是白名单隔离副本，禁止在项目根目录直接批量导入、打包或对玩家存档测试。

## 任务与汇报

每项工作必须有唯一 TASK-ID，并在开始前说明：

- 任务目标、负责人和版本；
- 依赖与是否允许并行；
- 允许修改的目录；
- 验收标准；
- 完成后需要更新的文档。

完成后按以下格式汇报：

```text
[TASK-ID]
[版本] v0.x.x
[状态] 已完成 / 部分完成 / 阻塞 / 需要确认
[完成内容]
[修改文件或产物]
[验证结果]
[已知风险]
[下一步建议]
[交给] Agent 名称
```

未经测试、构建或文件检查验证的内容，不得宣称已完成。只有总控可以宣布功能或版本验收完成。
