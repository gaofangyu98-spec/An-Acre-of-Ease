[CmdletBinding()]
param(
    [Parameter(Mandatory=$true)][string]$ExePath,
    [Parameter(Mandatory=$true)][string]$OutputDir
)

$ErrorActionPreference = 'Stop'
$projectRoot = [IO.Path]::GetFullPath((Join-Path $PSScriptRoot '..\..'))
$ExePath = [IO.Path]::GetFullPath($ExePath)
$OutputDir = [IO.Path]::GetFullPath($OutputDir)
$packageDir = [IO.Path]::GetDirectoryName($ExePath)
$r2Dir = Join-Path $projectRoot 'build\release-v0.1.0-r2-20261225-225327-be32f2e5'
$expectedR2Exe = '24a683fa06058fe2cc99a98abcd3f5851e6a57eef9281636e7f70b91a1c66e7f'
$expectedR2Pck = '424c3b54427b595d0ae05c92720a967f95c5563fafd37f23be3a98519bfd82aa'
$allowedPackage = @(
    'An-Acre-of-Ease-v0.2.0-win64.exe',
    'An-Acre-of-Ease-v0.2.0-win64.pck',
    'README.md',
    'MANIFEST-SHA256.txt'
)

if (-not (Test-Path -LiteralPath $ExePath -PathType Leaf)) { throw "EXE missing: $ExePath" }
if (-not (Test-Path -LiteralPath $r2Dir -PathType Container)) { throw "R2 directory missing: $r2Dir" }
if (Test-Path -LiteralPath $OutputDir) { throw "OutputDir already exists; refusing overwrite: $OutputDir" }
New-Item -ItemType Directory -Force -Path $OutputDir | Out-Null
$runtimeRoot = Join-Path $OutputDir 'runtime'
$app = Join-Path $runtimeRoot 'APPDATA'
$local = Join-Path $runtimeRoot 'LOCALAPPDATA'
$temp = Join-Path $runtimeRoot 'TEMP'
$profile = Join-Path $runtimeRoot 'USERPROFILE'
$logs = Join-Path $OutputDir 'logs'
New-Item -ItemType Directory -Force -Path $app,$local,$temp,$profile,$logs | Out-Null

Add-Type -TypeDefinition @'
using System;
using System.Collections.Concurrent;
using System.Collections.Generic;
using System.Drawing;
using System.Drawing.Imaging;
using System.IO;
using System.Runtime.InteropServices;
using System.Threading;

public static class YmxFinalAuditNative {
    [StructLayout(LayoutKind.Sequential)]
    public struct KEYBDINPUT {
        public ushort wVk;
        public ushort wScan;
        public uint dwFlags;
        public uint time;
        public UIntPtr dwExtraInfo;
    }

    [StructLayout(LayoutKind.Explicit, Size = 32)]
    public struct INPUT_UNION {
        [FieldOffset(0)] public KEYBDINPUT ki;
    }

    [StructLayout(LayoutKind.Sequential)]
    public struct INPUT {
        public uint type;
        public INPUT_UNION U;
    }

    [StructLayout(LayoutKind.Sequential)]
    public struct RECT { public int Left, Top, Right, Bottom; }

    [StructLayout(LayoutKind.Sequential)]
    public struct POINT { public int X, Y; }

    [DllImport("user32.dll", SetLastError = true)]
    public static extern uint SendInput(uint nInputs, INPUT[] inputs, int cbSize);
    [DllImport("user32.dll")]
    public static extern bool SetForegroundWindow(IntPtr hWnd);
    [DllImport("user32.dll")]
    public static extern bool BringWindowToTop(IntPtr hWnd);
    [DllImport("user32.dll")]
    public static extern bool ShowWindow(IntPtr hWnd, int command);
    [DllImport("user32.dll")]
    public static extern bool AttachThreadInput(uint idAttach, uint idAttachTo, bool attach);
    [DllImport("user32.dll")]
    public static extern IntPtr GetForegroundWindow();
    [DllImport("user32.dll")]
    public static extern uint GetWindowThreadProcessId(IntPtr hWnd, out uint processId);
    [DllImport("user32.dll")]
    public static extern bool IsWindowVisible(IntPtr hWnd);
    [DllImport("user32.dll")]
    public static extern bool GetClientRect(IntPtr hWnd, out RECT rect);
    [DllImport("user32.dll")]
    public static extern bool ClientToScreen(IntPtr hWnd, ref POINT point);
    [DllImport("user32.dll")]
    public static extern bool PostMessage(IntPtr hWnd, uint msg, IntPtr wParam, IntPtr lParam);

    public static int InputSize() { return Marshal.SizeOf(typeof(INPUT)); }
    public static uint ForegroundPid() {
        uint pid = 0;
        GetWindowThreadProcessId(GetForegroundWindow(), out pid);
        return pid;
    }
    public static bool ActivateForProcess(IntPtr hWnd, uint processId) {
        IntPtr foreground = GetForegroundWindow();
        uint foregroundPid = 0;
        uint foregroundThread = GetWindowThreadProcessId(foreground, out foregroundPid);
        uint targetThread = GetWindowThreadProcessId(hWnd, out processId);
        bool attached = false;
        try {
            if (foregroundThread != 0 && targetThread != 0 && foregroundThread != targetThread) {
                attached = AttachThreadInput(foregroundThread, targetThread, true);
            }
            ShowWindow(hWnd, 9);
            BringWindowToTop(hWnd);
            return SetForegroundWindow(hWnd);
        } finally {
            if (attached) AttachThreadInput(foregroundThread, targetThread, false);
        }
    }
    public static uint SendKey(ushort scanCode, bool down) {
        INPUT input = new INPUT();
        input.type = 1;
        input.U.ki.wVk = 0;
        input.U.ki.wScan = scanCode;
        // Use physical keyboard scan codes because the v0.2 InputMap binds
        // movement/tool actions by physical_keycode.
        input.U.ki.dwFlags = down ? 8u : 10u;
        input.U.ki.time = 0;
        input.U.ki.dwExtraInfo = UIntPtr.Zero;
        return SendInput(1, new INPUT[] { input }, InputSize());
    }
    public static string ClientRect(IntPtr hWnd) {
        RECT r;
        POINT p = new POINT();
        if (!GetClientRect(hWnd, out r) || !ClientToScreen(hWnd, ref p)) return "";
        return String.Format("{0},{1},{2},{3}", p.X, p.Y, r.Right - r.Left, r.Bottom - r.Top);
    }
    public static bool Capture(IntPtr hWnd, string path) {
        RECT r;
        POINT p = new POINT();
        if (!GetClientRect(hWnd, out r) || !ClientToScreen(hWnd, ref p)) return false;
        int width = r.Right - r.Left;
        int height = r.Bottom - r.Top;
        if (width <= 0 || height <= 0) return false;
        using (Bitmap bitmap = new Bitmap(width, height, PixelFormat.Format32bppArgb)) {
            using (Graphics graphics = Graphics.FromImage(bitmap)) {
                graphics.CopyFromScreen(p.X, p.Y, 0, 0, new Size(width, height), CopyPixelOperation.SourceCopy);
            }
            bitmap.Save(path, ImageFormat.Png);
        }
        return true;
    }
}

public static class YmxFinalAuditWatch {
    private static readonly ConcurrentQueue<string> Events = new ConcurrentQueue<string>();
    private static readonly List<FileSystemWatcher> Watchers = new List<FileSystemWatcher>();
    private static readonly ConcurrentDictionary<object, string> Labels = new ConcurrentDictionary<object, string>();
    private static readonly object Gate = new object();

    private static void Record(object sender, FileSystemEventArgs e) {
        string label = "unknown";
        string known;
        if (Labels.TryGetValue(sender, out known)) label = known;
        Events.Enqueue(String.Format("{0:o}\t{1}\t{2}\t{3}", DateTime.UtcNow, label, e.ChangeType, e.FullPath));
    }
    private static void RecordRename(object sender, RenamedEventArgs e) {
        string label = "unknown";
        string known;
        if (Labels.TryGetValue(sender, out known)) label = known;
        Events.Enqueue(String.Format("{0:o}\t{1}\tRenamed\t{2}\t{3}", DateTime.UtcNow, label, e.OldFullPath, e.FullPath));
    }
    private static void RecordError(object sender, ErrorEventArgs e) {
        string label = "unknown";
        string known;
        if (Labels.TryGetValue(sender, out known)) label = known;
        Events.Enqueue(String.Format("{0:o}\t{1}\tError\t{2}", DateTime.UtcNow, label, e.GetException().GetType().FullName));
    }
    public static void Start(string path, string label) {
        if (!Directory.Exists(path)) return;
        FileSystemWatcher watcher = new FileSystemWatcher(path);
        watcher.IncludeSubdirectories = true;
        watcher.Filter = "*";
        watcher.NotifyFilter = NotifyFilters.FileName | NotifyFilters.DirectoryName | NotifyFilters.LastWrite |
            NotifyFilters.Size | NotifyFilters.CreationTime | NotifyFilters.Attributes;
        watcher.InternalBufferSize = 65536;
        watcher.Created += Record;
        watcher.Changed += Record;
        watcher.Deleted += Record;
        watcher.Renamed += RecordRename;
        watcher.Error += RecordError;
        Labels[watcher] = label;
        lock (Gate) { Watchers.Add(watcher); }
        watcher.EnableRaisingEvents = true;
    }
    public static string[] StopAndDrain() {
        lock (Gate) {
            foreach (FileSystemWatcher watcher in Watchers) {
                try { watcher.EnableRaisingEvents = false; } catch { }
                try { watcher.Dispose(); } catch { }
                string ignored;
                Labels.TryRemove(watcher, out ignored);
            }
            Watchers.Clear();
        }
        Thread.Sleep(250);
        List<string> result = new List<string>();
        string item;
        while (Events.TryDequeue(out item)) result.Add(item);
        return result.ToArray();
    }
}
'@ -ReferencedAssemblies 'System.Drawing'

function Get-Sha256([string]$Path) {
    return (Get-FileHash -LiteralPath $Path -Algorithm SHA256).Hash.ToLowerInvariant()
}

function Get-TreeFingerprint([string]$Root) {
    $result = [ordered]@{}
    foreach ($file in @(Get-ChildItem -LiteralPath $Root -File -Recurse -Force)) {
        $relative = $file.FullName.Substring($Root.Length + 1)
        $result[$relative] = [ordered]@{
            bytes = [int64]$file.Length
            sha256 = Get-Sha256 $file.FullName
        }
    }
    return $result
}

function Get-TreeSummary([string]$Root) {
    $files = @(Get-ChildItem -LiteralPath $Root -File -Recurse -Force)
    $dirs = @(Get-ChildItem -LiteralPath $Root -Directory -Recurse -Force)
    $bad = @($files | Where-Object { $allowedPackage -notcontains $_.Name })
    return [ordered]@{
        file_count = $files.Count
        directory_count = $dirs.Count
        bad_files = @($bad | ForEach-Object { $_.FullName.Substring($Root.Length + 1) })
        files = @($files | ForEach-Object { $_.FullName.Substring($Root.Length + 1) } | Sort-Object)
    }
}

function Test-Under([string]$Path, [string]$Root) {
    $p = [IO.Path]::GetFullPath($Path).TrimEnd('\')
    $r = [IO.Path]::GetFullPath($Root).TrimEnd('\')
    return $p.Equals($r, [StringComparison]::OrdinalIgnoreCase) -or $p.StartsWith($r + '\', [StringComparison]::OrdinalIgnoreCase)
}

function Read-Save([string]$Path) {
    if (-not (Test-Path -LiteralPath $Path -PathType Leaf)) { return $null }
    try {
        $bytes = [IO.File]::ReadAllBytes($Path)
        $raw = [IO.File]::ReadAllText($Path, [Text.Encoding]::UTF8)
        if ([string]::IsNullOrWhiteSpace($raw)) { return $null }
        $object = $raw | ConvertFrom-Json
        return [ordered]@{ path = $Path; bytes = $bytes; raw = $raw; object = $object; sha256 = Get-Sha256 $Path }
    } catch {
        return $null
    }
}

function Wait-Save([string]$Path, [scriptblock]$Predicate, [string]$Label, [int]$TimeoutSeconds = 15) {
    $deadline = (Get-Date).AddSeconds($TimeoutSeconds)
    while ((Get-Date) -lt $deadline) {
        $save = Read-Save $Path
        if ($null -ne $save) {
            $ok = & $Predicate $save.object
            if ($ok) { return $save }
        }
        Start-Sleep -Milliseconds 100
    }
    throw "Timed out waiting for save condition: $Label"
}

function Wait-Window([Diagnostics.Process]$Process) {
    $deadline = (Get-Date).AddSeconds(15)
    while ((Get-Date) -lt $deadline) {
        $Process.Refresh()
        if ($Process.HasExited) { throw "Game exited before visible window: $($Process.ExitCode)" }
        if ($Process.MainWindowHandle -ne [IntPtr]::Zero -and [YmxFinalAuditNative]::IsWindowVisible($Process.MainWindowHandle)) {
            return $Process.MainWindowHandle
        }
        Start-Sleep -Milliseconds 100
    }
    throw 'Visible game window timeout'
}

function Ensure-Foreground([Diagnostics.Process]$Process, [IntPtr]$Hwnd, [string]$Label) {
    $Process.Refresh()
    if ($Process.HasExited) { throw "${Label}: process exited" }
    $set = $false
    $deadline = (Get-Date).AddSeconds(2)
    while ((Get-Date) -lt $deadline) {
        $set = [YmxFinalAuditNative]::ActivateForProcess($Hwnd, [uint32]$Process.Id)
        if ([YmxFinalAuditNative]::ForegroundPid() -eq [uint32]$Process.Id) {
            return $set
        }
        Start-Sleep -Milliseconds 100
    }
    throw "${Label}: foreground PID is $([YmxFinalAuditNative]::ForegroundPid()), expected $($Process.Id), SetForegroundWindow=$set"
}

$inputLog = New-Object System.Collections.ArrayList
$gameProcess = $null
$gameHwnd = [IntPtr]::Zero
$gamePid = 0

function Send-AuditKey([string]$Name, [int]$ScanCode, [int]$HoldMilliseconds = 90) {
    if ($null -eq $gameProcess -or $gameHwnd -eq [IntPtr]::Zero) { throw "No active game window for key $Name" }
    $record = [ordered]@{
        name = $Name
        scan_code = $ScanCode
        hold_ms = $HoldMilliseconds
        input_size = [YmxFinalAuditNative]::InputSize()
        foreground_before = 0
        foreground_after_down = 0
        foreground_after_up = 0
        send_down = 0
        send_up = 0
        set_foreground = $false
        success = $false
        error = ''
    }
    $downSent = $false
    try {
        $record.set_foreground = Ensure-Foreground $gameProcess $gameHwnd $Name
        $record.foreground_before = [YmxFinalAuditNative]::ForegroundPid()
        if ($record.foreground_before -ne $gamePid) { throw "foreground before key is $($record.foreground_before)" }
        $record.send_down = [int][YmxFinalAuditNative]::SendKey([System.UInt16]$ScanCode, $true)
        if ($record.send_down -ne 1) { throw "SendInput keydown returned $($record.send_down)" }
        $downSent = $true
        $record.foreground_after_down = [YmxFinalAuditNative]::ForegroundPid()
        if ($record.foreground_after_down -ne $gamePid) { throw "foreground lost after keydown: $($record.foreground_after_down)" }
        $end = (Get-Date).AddMilliseconds($HoldMilliseconds)
        while ((Get-Date) -lt $end) {
            $gameProcess.Refresh()
            if ($gameProcess.HasExited) { throw "process exited while holding key" }
            if ([YmxFinalAuditNative]::ForegroundPid() -ne $gamePid) { throw "foreground lost while holding key" }
            Start-Sleep -Milliseconds 40
        }
        $record.send_up = [int][YmxFinalAuditNative]::SendKey([System.UInt16]$ScanCode, $false)
        $downSent = $false
        if ($record.send_up -ne 1) { throw "SendInput keyup returned $($record.send_up)" }
        $record.foreground_after_up = [YmxFinalAuditNative]::ForegroundPid()
        if ($record.foreground_after_up -ne $gamePid) { throw "foreground lost after keyup: $($record.foreground_after_up)" }
        $record.success = $true
    } catch {
        $record.error = $_.Exception.Message
        if ($downSent) {
            try { $record.send_up = [int][YmxFinalAuditNative]::SendKey([System.UInt16]$ScanCode, $false) } catch { }
        }
    }
    [void]$inputLog.Add($record)
    if (-not $record.success) { throw "Input $Name failed: $($record.error)" }
    Start-Sleep -Milliseconds 100
}

function Capture-Game([string]$Name) {
    $path = Join-Path $OutputDir ($Name + '.png')
    $ok = [YmxFinalAuditNative]::Capture($gameHwnd, $path)
    if (-not $ok) { throw "Screenshot failed: $Name" }
    return $path
}

function Start-Game {
    $psi = [Diagnostics.ProcessStartInfo]::new()
    $psi.FileName = $ExePath
    $psi.WorkingDirectory = $runtimeRoot
    $psi.UseShellExecute = $false
    $psi.CreateNoWindow = $false
    $process = [Diagnostics.Process]::Start($psi)
    $hwnd = Wait-Window $process
    $process.Refresh()
    $script:gameProcess = $process
    $script:gameHwnd = $hwnd
    $script:gamePid = $process.Id
    return $process
}

function Close-Game([Diagnostics.Process]$Process, [IntPtr]$Hwnd) {
    if ($null -eq $Process) { return }
    try {
        $Process.Refresh()
        if (-not $Process.HasExited) {
            $posted = [YmxFinalAuditNative]::PostMessage($Hwnd, 0x0010, [IntPtr]::Zero, [IntPtr]::Zero)
            if (-not $Process.WaitForExit(15000)) {
                try { $Process.CloseMainWindow() | Out-Null } catch { }
                if (-not $Process.WaitForExit(5000)) { $Process.Kill(); $Process.WaitForExit(5000) }
            }
        }
    } catch { }
}

function Write-Utf8([string]$Path, [string]$Text) {
    [IO.File]::WriteAllText($Path, $Text, (New-Object Text.UTF8Encoding($false)))
}

$oldApp = $env:APPDATA
$oldLocal = $env:LOCALAPPDATA
$oldTemp = $env:TEMP
$oldTmp = $env:TMP
$oldProfile = $env:USERPROFILE
$packageBefore = $null
$r2Before = $null
$packageAfter = $null
$r2After = $null
$isolatedParent = Join-Path $projectRoot 'build\isolated'
$eventsRaw = @()
$eventRecords = New-Object System.Collections.ArrayList
$unexpectedEvents = New-Object System.Collections.ArrayList
$failure = $null
$status = 'FAIL'
$firstSave = $null
$secondSave = $null
$secondLoad = $null
$savePath = $null
$firstExit = $null
$secondExit = $null
$inputSize = [YmxFinalAuditNative]::InputSize()

try {
    if ($inputSize -ne 40) { throw "Unexpected x64 INPUT size: $inputSize" }
    $packageBefore = Get-TreeFingerprint $packageDir
    $r2Before = Get-TreeFingerprint $r2Dir
    $packageSummaryBefore = Get-TreeSummary $packageDir
    $packagePck = Join-Path $packageDir 'An-Acre-of-Ease-v0.2.0-win64.pck'
    $pckText = [Text.Encoding]::UTF8.GetString([IO.File]::ReadAllBytes($packagePck))
    $forbiddenPatterns = @('res://tests/','res://docs/','res://tools/','.preview/','.dsh-acl-recovery/')
    $pckForbidden = @($forbiddenPatterns | Where-Object { $pckText.Contains($_) })
    $r2Exe = Join-Path $r2Dir 'An-Acre-of-Ease-v0.1.0-win64.exe'
    $r2Pck = Join-Path $r2Dir 'An-Acre-of-Ease-v0.1.0-win64.pck'
    if ((Get-Sha256 $r2Exe) -ne $expectedR2Exe) { throw 'R2 EXE baseline hash mismatch before run' }
    if ((Get-Sha256 $r2Pck) -ne $expectedR2Pck) { throw 'R2 PCK baseline hash mismatch before run' }
    if ($packageSummaryBefore.file_count -ne 4 -or $packageSummaryBefore.directory_count -ne 0 -or $packageSummaryBefore.bad_files.Count -ne 0) { throw 'Final package whitelist failed before run' }
    if ($pckForbidden.Count -ne 0) { throw 'PCK forbidden path scan failed before run' }

    [YmxFinalAuditWatch]::Start($projectRoot, 'project-tree')
    $env:APPDATA = $app
    $env:LOCALAPPDATA = $local
    $env:TEMP = $temp
    $env:TMP = $temp
    $env:USERPROFILE = $profile

    $gameProcess = Start-Game
    $firstExit = @{ pid = $gamePid; hwnd = $gameHwnd.ToInt64(); visible = [YmxFinalAuditNative]::IsWindowVisible($gameHwnd); foreground_pid = [YmxFinalAuditNative]::ForegroundPid() }
    $appDataRoot = Join-Path $app 'Godot\app_userdata'
    $userRoot = $null
    $userDeadline = (Get-Date).AddSeconds(15)
    while ((Get-Date) -lt $userDeadline) {
        $dirs = @(Get-ChildItem -LiteralPath $appDataRoot -Directory -ErrorAction SilentlyContinue)
        if ($dirs.Count -gt 0) { $userRoot = $dirs[0].FullName; break }
        Start-Sleep -Milliseconds 100
    }
    if ([string]::IsNullOrWhiteSpace($userRoot)) { throw 'Godot app_userdata directory not found in isolated APPDATA' }
    $savePath = Join-Path $userRoot 'savegame.json'
    $initial = Wait-Save $savePath { param($s) $s.state_revision -eq 0 } 'initial save revision 0'

    Send-AuditKey 'Tab' 0x0F 90
    Start-Sleep -Milliseconds 300
    Capture-Game 'after-tab-open'
    Send-AuditKey 'Esc' 0x01 90
    Start-Sleep -Milliseconds 300
    Capture-Game 'after-tab-close'

    Send-AuditKey 'MoveRight' 0x20 650
    Send-AuditKey 'ToolTill' 0x02 90
    Send-AuditKey 'InteractTill' 0x12 90
    $tillSave = Wait-Save $savePath { param($s) $tile = @($s.farm.tiles | Where-Object { $_.tile_id -eq 'r0c0' })[0]; $s.state_revision -ge 1 -and $tile.soil_state -eq 'tilled' } 'till r0c0'

    Send-AuditKey 'ToolPlant' 0x03 90
    Send-AuditKey 'InteractPlantSpace' 0x39 90
    $plantSave = Wait-Save $savePath { param($s) $tile = @($s.farm.tiles | Where-Object { $_.tile_id -eq 'r0c0' })[0]; $s.state_revision -ge 2 -and $null -ne $tile.crop_instance_id -and $s.economy.items.seed_radish -eq 5 } 'plant r0c0'

    Send-AuditKey 'ToolWater' 0x04 90
    Send-AuditKey 'InteractWaterE' 0x12 90
    $firstSave = Wait-Save $savePath { param($s) $tile = @($s.farm.tiles | Where-Object { $_.tile_id -eq 'r0c0' })[0]; $s.state_revision -ge 3 -and $null -ne $tile.crop_instance_id -and $tile.watered_today -eq $true -and $s.economy.items.seed_radish -eq 5 } 'water r0c0'
    Capture-Game 'after-farm-actions'
    Close-Game $gameProcess $gameHwnd
    $gameProcess.Refresh()
    $firstExit = [ordered]@{ pid = $firstExit.pid; hwnd = $firstExit.hwnd; visible = $firstExit.visible; foreground_pid = $firstExit.foreground_pid; exit_code = $gameProcess.ExitCode }
    if ($gameProcess.ExitCode -ne 0) { throw "First game exit code $($gameProcess.ExitCode)" }
    $firstSave = Read-Save $savePath
    if ($null -eq $firstSave) { throw 'First post-exit save unreadable' }

    $gameProcess = $null
    $gameHwnd = [IntPtr]::Zero
    $gameProcess = Start-Game
    $secondPid = $gamePid
    $secondHwnd = $gameHwnd
    $secondLoad = Wait-Save $savePath { param($s) $s.state_revision -eq $firstSave.object.state_revision -and $s.save_id -eq $firstSave.object.save_id -and $s.checksum -eq $firstSave.object.checksum } 'restart load changed save'
    $secondLaunch = [ordered]@{ pid = $secondPid; hwnd = $secondHwnd.ToInt64(); visible = [YmxFinalAuditNative]::IsWindowVisible($secondHwnd); foreground_pid = [YmxFinalAuditNative]::ForegroundPid() }
    Start-Sleep -Milliseconds 500
    Close-Game $gameProcess $gameHwnd
    $gameProcess.Refresh()
    $secondExit = [ordered]@{ pid = $secondPid; hwnd = $secondHwnd.ToInt64(); visible = $secondLaunch.visible; foreground_pid = $secondLaunch.foreground_pid; exit_code = $gameProcess.ExitCode }
    if ($gameProcess.ExitCode -ne 0) { throw "Second game exit code $($gameProcess.ExitCode)" }
    $secondSave = Read-Save $savePath
    if ($null -eq $secondSave) { throw 'Second post-exit save unreadable' }
    if (-not [System.Linq.Enumerable]::SequenceEqual([byte[]]$firstSave.bytes, [byte[]]$secondSave.bytes)) { throw 'Restart save bytes differ' }
    if ($firstSave.raw -cne $secondSave.raw) { throw 'Restart save text differs' }
    if ($firstSave.object.state_revision -ne $secondSave.object.state_revision) { throw 'Restart state_revision differs' }
    if ($firstSave.object.save_id -ne $secondSave.object.save_id) { throw 'Restart save_id differs' }
    if ($firstSave.object.checksum -ne $secondSave.object.checksum) { throw 'Restart checksum differs' }
    $secondSave = $secondSave
    $packageAfter = Get-TreeFingerprint $packageDir
    $r2After = Get-TreeFingerprint $r2Dir
    $status = 'PASS'
} catch {
    $failure = $_.Exception.Message
} finally {
    if ($null -ne $gameProcess) { Close-Game $gameProcess $gameHwnd }
    $eventsRaw = @([YmxFinalAuditWatch]::StopAndDrain())
    $env:APPDATA = $oldApp
    $env:LOCALAPPDATA = $oldLocal
    $env:TEMP = $oldTemp
    $env:TMP = $oldTmp
    $env:USERPROFILE = $oldProfile
}

if ($null -eq $packageAfter) { try { $packageAfter = Get-TreeFingerprint $packageDir } catch { } }
if ($null -eq $r2After) { try { $r2After = Get-TreeFingerprint $r2Dir } catch { } }

foreach ($line in $eventsRaw) {
    $parts = $line -split "`t", 4
    if ($parts.Count -lt 4) { continue }
    $paths = @($parts[3])
    if ($parts[2] -eq 'Renamed') { $paths = @($parts[3] -split "`t", 2) }
    foreach ($path in $paths) {
        if ([string]::IsNullOrWhiteSpace($path)) { continue }
        $scope = 'outside_scope'
        $expected = $false
        if (Test-Under $path $OutputDir) { $scope = 'isolated_audit'; $expected = $true }
        elseif (Test-Under $path $packageDir) { $scope = 'final_package'; $expected = $false }
        elseif (Test-Under $path $r2Dir) { $scope = 'v010_r2'; $expected = $false }
        elseif ($path.Equals($isolatedParent, [StringComparison]::OrdinalIgnoreCase)) { $scope = 'isolated_parent_metadata'; $expected = $true }
        elseif (Test-Under $path $projectRoot) { $scope = 'project_tree'; $expected = $false }
        $event = [ordered]@{ utc = $parts[0]; watcher = $parts[1]; change = $parts[2]; path = $path; scope = $scope; expected = $expected }
        [void]$eventRecords.Add($event)
        if (-not $expected) { [void]$unexpectedEvents.Add($event) }
    }
}

$packageChanged = $false
$r2Changed = $false
if ($null -ne $packageBefore -and $null -ne $packageAfter) { $packageChanged = ((ConvertTo-Json $packageBefore -Depth 8 -Compress) -cne (ConvertTo-Json $packageAfter -Depth 8 -Compress)) }
if ($null -ne $r2Before -and $null -ne $r2After) { $r2Changed = ((ConvertTo-Json $r2Before -Depth 8 -Compress) -cne (ConvertTo-Json $r2After -Depth 8 -Compress)) }
if ($unexpectedEvents.Count -gt 0) { $status = 'FAIL'; if ([string]::IsNullOrWhiteSpace($failure)) { $failure = 'Unexpected write events observed outside isolated audit root' } }
if ($packageChanged) { $status = 'FAIL'; if ([string]::IsNullOrWhiteSpace($failure)) { $failure = 'Final package fingerprint changed' } }
if ($r2Changed) { $status = 'FAIL'; if ([string]::IsNullOrWhiteSpace($failure)) { $failure = 'v0.1 R2 fingerprint changed' } }

$secondComparison = $null
if ($null -ne $firstSave -and $null -ne $secondSave) {
    $secondComparison = [ordered]@{
        exact_bytes = [System.Linq.Enumerable]::SequenceEqual([byte[]]$firstSave.bytes, [byte[]]$secondSave.bytes)
        exact_text = ($firstSave.raw -ceq $secondSave.raw)
        first_bytes = $firstSave.bytes.Length
        second_bytes = $secondSave.bytes.Length
        first_sha256 = $firstSave.sha256
        second_sha256 = $secondSave.sha256
        root_fields_before = @($firstSave.object.PSObject.Properties).Count
        root_fields_after = @($secondSave.object.PSObject.Properties).Count
        save_version_before = $firstSave.object.save_version
        save_version_after = $secondSave.object.save_version
        save_id_equal = ($firstSave.object.save_id -eq $secondSave.object.save_id)
        checksum_equal = ($firstSave.object.checksum -eq $secondSave.object.checksum)
        state_revision_before = $firstSave.object.state_revision
        state_revision_after = $secondSave.object.state_revision
        tmp_exists = Test-Path -LiteralPath (Join-Path $userRoot 'savegame.tmp') -PathType Leaf
        lock_exists = Test-Path -LiteralPath (Join-Path $userRoot 'savegame.lock') -PathType Leaf
        lock_bytes = if (Test-Path -LiteralPath (Join-Path $userRoot 'savegame.lock') -PathType Leaf) { (Get-Item -LiteralPath (Join-Path $userRoot 'savegame.lock')).Length } else { -1 }
    }
}

$finalSummary = [ordered]@{
    task = 'TASK-024-QA-IO-INPUT'
    version = 'v0.2.0'
    status = $status
    failure = $failure
    project_root = $projectRoot
    package_dir = $packageDir
    output_dir = $OutputDir
    runtime_root = $runtimeRoot
    input_struct_size = $inputSize
    input_all_success = (@($inputLog | Where-Object { -not $_.success }).Count -eq 0 -and $inputLog.Count -gt 0)
    input_records = @($inputLog)
    first_launch = $firstExit
    second_launch = $secondExit
    save_path = $savePath
    first_save_revision = if ($null -ne $firstSave) { $firstSave.object.state_revision } else { $null }
    first_save_tile_r0c0 = if ($null -ne $firstSave) { @($firstSave.object.farm.tiles | Where-Object { $_.tile_id -eq 'r0c0' })[0] } else { $null }
    first_save_seed_radish = if ($null -ne $firstSave) { $firstSave.object.economy.items.seed_radish } else { $null }
    restart = $secondComparison
    package_fingerprint_changed = $packageChanged
    r2_fingerprint_changed = $r2Changed
    watcher_scope = 'project root recursive; package/R2/source writes classified; audit root and isolated-container metadata are expected'
    watcher_event_count = $eventRecords.Count
    watcher_unique_path_change_count = @($eventRecords | ForEach-Object { "$($_.change)|$($_.path)" } | Sort-Object -Unique).Count
    watcher_unexpected_event_count = $unexpectedEvents.Count
    watcher_unexpected_events = @($unexpectedEvents)
    watcher_events = @($eventRecords)
    package_before = $packageBefore
    package_after = $packageAfter
    r2_before = $r2Before
    r2_after = $r2After
    package_whitelist_before = $packageSummaryBefore
    pck_forbidden_scan = @($pckForbidden)
}

Write-Utf8 (Join-Path $OutputDir 'TASK-024-QA-IO-INPUT-summary.json') ($finalSummary | ConvertTo-Json -Depth 20)
Write-Utf8 (Join-Path $OutputDir 'input-sendinput-records.json') ($inputLog | ConvertTo-Json -Depth 12)
Write-Utf8 (Join-Path $OutputDir 'write-monitor-events.json') ($eventRecords | ConvertTo-Json -Depth 12)
if ($null -ne $secondComparison) { Write-Utf8 (Join-Path $OutputDir 'restart-compare.json') ($secondComparison | ConvertTo-Json -Depth 12) }
$lines = @(
    "TASK=TASK-024-QA-IO-INPUT",
    "STATUS=$status",
    "INPUT_SIZE=$inputSize",
    "INPUT_RECORDS=$($inputLog.Count)",
    "INPUT_ALL_SUCCESS=$(@($inputLog | Where-Object { -not $_.success }).Count -eq 0 -and $inputLog.Count -gt 0)",
    "FIRST_EXIT=$($firstExit.exit_code)",
    "SECOND_EXIT=$($secondExit.exit_code)",
    "FIRST_SAVE_REVISION=$($finalSummary.first_save_revision)",
    "FIRST_SAVE_TILE_R0C0_SOIL=$($finalSummary.first_save_tile_r0c0.soil_state)",
    "FIRST_SAVE_TILE_R0C0_CROP=$($null -ne $finalSummary.first_save_tile_r0c0.crop_instance_id)",
    "FIRST_SAVE_TILE_R0C0_WATERED=$($finalSummary.first_save_tile_r0c0.watered_today)",
    "FIRST_SAVE_SEED_RADISH=$($finalSummary.first_save_seed_radish)",
    "RESTART_EXACT_BYTES=$($secondComparison.exact_bytes)",
    "RESTART_EXACT_TEXT=$($secondComparison.exact_text)",
    "RESTART_ROOT_FIELDS=$($secondComparison.root_fields_before)/$($secondComparison.root_fields_after)",
    "PACKAGE_CHANGED=$packageChanged",
    "R2_CHANGED=$r2Changed",
    "WATCH_EVENTS=$($eventRecords.Count)",
    "WATCH_UNEXPECTED=$($unexpectedEvents.Count)",
    "SUMMARY=$(Join-Path $OutputDir 'TASK-024-QA-IO-INPUT-summary.json')"
)
Write-Utf8 (Join-Path $OutputDir 'audit.log') ($lines -join [Environment]::NewLine)
$lines | ForEach-Object { Write-Output $_ }
if ($status -ne 'PASS') { exit 1 }
exit 0
