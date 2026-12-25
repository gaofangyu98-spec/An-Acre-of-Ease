# 《一亩闲》项目快照

```yaml
project: 一亩闲
version: v0.1.0
context_revision: 9
sync_status: ready
editor: 4.8.stable.official.6b1d9928d
save_backend_target: Godot 原生安全换档，见 D-017；统一回归、真实窗口自动化试玩和最终 R2 本地交付冒烟通过
goal: 本地 Windows x86_64 中文可玩版
stage: 5/5
phase: v0.1.0 最终本地交付验收完成；按版本授权 Git 提交与推送
authorization: 用户已授权每个完成版本保留原始提交粒度并推送到指定远程；禁止 squash/rebase
git_write_authorized: true
git_remote_target: https://github.com/gaofangyu98-spec/An-Acre-of-Ease
real_save_integration: true
real_save_scope: isolated APPDATA and visible Windows export verified; clean-machine check remains outside scope
playable_verified: true
playable_verification_scope: visible export automation completed two rounds, order/sale, expansion, refill and restart; final R2 package independently launched twice with exact save recovery; human manual play remains outside scope
v010_final_package: build/release-v0.1.0-r2-20261225-225327-be32f2e5
```

**目标**：首屏进入田园，连续完成两轮、订单或直售、扩建、继续种植并可重启恢复。总控在授权内持续推进，不逐步等待用户确认。禁止另行发布、Git 写入、删文件、改存档格式、读密钥或碰玩家存档。

## 从这里恢复

1. 读 [协作规则](../AGENTS.md) 和本页；[交接](HANDOFF.md)、[问题](ISSUES.md) 的 `context_revision` 必须与这里相同，且本页为 `ready`。不同步时由总控核实并修复，不按旧指令改文件。进度号不是存档版本。
2. 用群目标、成员活动、已返回的证据和实际文件确认哪一步已做、谁在写；按 TASK-ID 找交接，不重派正在运行的任务，不靠私聊记忆推断。若原任务已意外结束，仅续做未完成部分。总控发布新修订时先标 `updating`、最后发布 `ready`。
3. 需要时查 [任务与所有权](TASKS.md)、[可玩标准](PROJECT.md)、[状态协议](STATE.md)、[验收门槛](ROADMAP.md)、[决策](DECISIONS.md)。测试只使用隔离项目；未经运行或导出不标通过。

## 交付事实与分工

- TASK-001 至 TASK-005 已完成；Godot `4.8.stable.official.6b1d9928d` Standard、同版模板、状态层、原生安全保存、锁、故障夹具、中文客户端闭环和 26 个占位资源均有可追溯证据。
- TASK-006 里程碑统一回归已完成：状态 `1665/0`、QA 状态 `664/0`、客户端契约 `21/0`、原生 Windows I/O `31/0`；两条经济路线、两轮生长、扩建、三种窗口尺寸和 PCK 白名单均通过。
- TASK-006-PLAY-R5-GUI-FOLLOWUP 已完成：真实可见窗口使用 91 组 Win32 输入完成两轮种植、订单/直售、扩建、第三行补种和两次重启；最终 `revision=69/day=5/gold=15/seeds=0/unlocked=9`，P0/P1 为 0。
- TASK-007 R2 最终包已完成并独立验收：`build/release-v0.1.0-r2-20261225-225327-be32f2e5` 递归 4 文件、0 子目录、0 禁入项；QA 在包外全新隔离环境启动两次，退出码 `0/0`，生成并校验三槽存档，重启前后 11 个根字段和字节完全一致。
- TASK-008 总控验收已完成；R2 是唯一最终本地交付对象。Git 写入仍未授权；未来若授权，按 D-018 保留本地原始提交粒度，不 squash 或合并。测试节奏按 D-019：完成大版本后统一回归，小改动不重复跑整套。
- v0.2.0 目前仅完成只读方案评审，未修改代码、资源、配置、存档格式或基线文档；待用户后续授权/阶段安排后再启动实现。
