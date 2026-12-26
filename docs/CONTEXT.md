# 《一亩闲》项目快照

```yaml
project: 一亩闲
version: v0.2.0
previous_version: v0.1.0 (已验收、提交并推送)
context_revision: 13
sync_status: ready
editor: 4.8.stable.official.6b1d9928d
stage: 5/5
phase: v0.2.0 已验收、已提交并按原始粒度逐个推送
v020_package: build/release-v0.2.0-20261226-033232-01ad28d0
v010_commit: 925085fe1e6364dad4c8c0fff9780a82977eaf4a
v010_final_package: build/release-v0.1.0-r2-20261225-225327-be32f2e5
save_version: 1
real_save_integration: true
playable_verified: true
playable_verification_scope: v0.2 同一 Windows 主机包外隔离可见窗口已验证真实按键农务、重启字节一致和监测范围内无非预期写入；不等同真人试玩或真正干净机器
git_write_authorized: true
git_remote_target: https://github.com/gaofangyu98-spec/An-Acre-of-Ease
```

## 当前结果和下一步

- 阶段 1–5 已通过。轻量俯视地图、角色移动、碰撞、镜头、邻近农务、两轮经济、订单/直售、扩建和九格可达均有隔离证据；统一回归 674 项、原生 I/O 34 项均无失败，P0/P1/P2/P3 产品缺陷均为 0。
- [第二版四文件包](../build/release-v0.2.0-20261226-033232-01ad28d0/) 已冻结，不重打包；QA 以同一最终 EXE 完成 9 个真实物理输入、`r0c0` 锄地/播种/浇水、`revision=3` 重启字节一致和监测范围内无非预期写入。v0.1 R2 哈希保持不变。
- Release 已把实测 v0.2 配置模板保存到 `tools/v020/`，默认隔离构建不依赖临时 tabfix 副本。v0.2.0 已按用户授权保留三笔提交原始粒度并逐个推送到 `origin/main`；未执行标签、Release、删除或密钥操作。
- 正常存档、日志和缓存均位于专用包外隔离运行区；写入监测不扩展为整机零写入结论。保留同一主机、自动化输入、非真人试玩、非干净机器及断电/磁盘满/长期占锁等边界。

## 恢复顺序

1. 读 [协作规则](../AGENTS.md)、本页、[交接](HANDOFF.md)、[问题](ISSUES.md)，确认三份 `context_revision` 相同且本页为 `ready`。修订号不是游戏进度或存档版本。
2. 核对群目标、成员活动、作业、实物与 Git；运行中的任务不重派。仅总控可按 [D-013](DECISIONS.md) 修复不同步记录，先 `updating`，最后发布 `ready`。
3. 查 [任务与所有权](TASKS.md)、[项目](PROJECT.md)、[协议](STATE.md)、[路线](ROADMAP.md)。只在白名单隔离副本、独立用户目录和包外日志下运行；按版本统一回归，仅对明确缺口定向复测。

## 冻结历史

v0.1.0 的固定九宫格原型已完成 TASK-001 至 TASK-008，证据见 [R8](HANDOFF.md) 与 [R2 交付包](../build/release-v0.1.0-r2-20261225-225327-be32f2e5/)。其 91 组 Win32 输入和两次恢复仅对应 v0.1.0，不沿用为第二版的窗口证据。
