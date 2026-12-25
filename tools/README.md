# 本地隔离工具入口

本目录只提供 TASK-002-TOOLS 的本地工具入口，不执行 Git 写操作，不读取密钥，不接触玩家存档。

## 固定工具链

`install-portable-godot.ps1` 只允许使用项目内 `build/release-tools/`：

```powershell
powershell.exe -NoProfile -ExecutionPolicy Bypass -File .\tools\install-portable-godot.ps1
powershell.exe -NoProfile -ExecutionPolicy Bypass -File .\tools\verify-toolchain.ps1
```

工具脚本会校验官方 Godot 4.8-stable Standard Windows x86_64 编辑器和同版本 Export Templates 的 SHA-256，编辑器使用便携解压，不改系统安装和 PATH。

## 白名单隔离副本

不要从项目根目录启动 Godot。先复制生产白名单文件到 `build/isolated/`：

```powershell
$isolated = & powershell.exe -NoProfile -ExecutionPolicy Bypass -File .\tools\prepare-isolated.ps1
# 输出中的 ISOLATED_PROJECT 作为下一条命令的 -ProjectDir
powershell.exe -NoProfile -ExecutionPolicy Bypass -File .\tools\run-isolated.ps1 `
  -ProjectDir 'D:\Gao\一亩闲\build\isolated\run-YYYYMMDD-HHmmss-fff' -Mode check
```

默认副本只复制：

- `project.godot`
- `export_presets.cfg`
- `game/` 内的 `.gd`、`.tscn`、`.tres`、`.res`、`.json`、图片文件
- `assets/placeholders/` 内的占位资源

只有状态夹具需要时才显式加入 `-IncludeTests`。`.preview/`、密钥、ACL 恢复目录和无关扩展名不会复制。每次副本使用新目录，目标已存在时脚本拒绝覆盖。

## 隔离运行模式

`run-isolated.ps1` 只接受 `build/isolated/` 下的项目副本，并将 `APPDATA`、`LOCALAPPDATA`、`TEMP`、`TMP` 指向副本内的隔离目录：

```powershell
# 工程解析（静态/导入检查）
pwsh -NoProfile -ExecutionPolicy Bypass -File .\tools\run-isolated.ps1 -ProjectDir $isolated -Mode check

# 启动试玩副本（运行结果另行记录）
pwsh -NoProfile -ExecutionPolicy Bypass -File .\tools\run-isolated.ps1 -ProjectDir $isolated -Mode run

# 仅在主场景和模板就绪后导出到副本内 build/
pwsh -NoProfile -ExecutionPolicy Bypass -File .\tools\run-isolated.ps1 -ProjectDir $isolated -Mode export

# 状态夹具需显式加入 -IncludeTests，且脚本路径必须是 res:// 相对路径
powershell.exe -NoProfile -ExecutionPolicy Bypass -File .\tools\run-isolated.ps1 `
  -ProjectDir $isolated -Mode script -ScriptPath 'res://tests/fixtures/state/run_state_tests.gd'
```

隔离副本内产生的 `.isolated-appdata/`、`.isolated-temp/`、`.isolated-logs/` 和构建产物只用于本次验证；不得复制回项目根目录。真实 I/O 测试还必须使用独立的测试项目和 `YiMuXian_QA_AppData`，不能使用玩家已有存档。

## 验证分层

- 静态检查：PowerShell 文件/配置检查，不等于 Godot 运行通过。
- 运行验证：隔离副本 `-Mode check/run/script`，记录退出码与日志路径。
- 导出验证：隔离副本 `-Mode export`，记录版本、模板、产物和 SHA-256。
- 干净环境实测：由 QA/总控在独立路径复核，不由本工具入口冒充完成。
