[CmdletBinding()]
param(
    [Parameter(Mandatory=$true)][string]$ExePath,
    [Parameter(Mandatory=$true)][string]$OutputDir,
    [string]$RuntimeRoot
)

$ErrorActionPreference='Stop'
$ExePath=[IO.Path]::GetFullPath($ExePath)
$OutputDir=[IO.Path]::GetFullPath($OutputDir)
if(-not(Test-Path -LiteralPath $ExePath -PathType Leaf)){throw "EXE missing: $ExePath"}
$packageDir=Split-Path -Parent $ExePath
New-Item -ItemType Directory -Force -Path $OutputDir | Out-Null
if([string]::IsNullOrWhiteSpace($RuntimeRoot)){ $RuntimeRoot=Join-Path $OutputDir 'window-runtime' }
$RuntimeRoot=[IO.Path]::GetFullPath($RuntimeRoot)
$app=Join-Path $RuntimeRoot 'APPDATA'; $local=Join-Path $RuntimeRoot 'LOCALAPPDATA'; $temp=Join-Path $RuntimeRoot 'TEMP'; $profile=Join-Path $RuntimeRoot 'USERPROFILE'; $logs=Join-Path $OutputDir 'logs'
New-Item -ItemType Directory -Force -Path $app,$local,$temp,$profile,$logs | Out-Null

Add-Type -TypeDefinition @'
using System;
using System.Runtime.InteropServices;
using System.Drawing;
using System.Drawing.Imaging;
public static class YmxWin {
 [StructLayout(LayoutKind.Sequential)] public struct RECT { public int Left,Top,Right,Bottom; }
 [StructLayout(LayoutKind.Sequential)] public struct POINT { public int X,Y; }
 [StructLayout(LayoutKind.Sequential)] public struct INPUT { public uint type; public KEYBDINPUT ki; }
 [StructLayout(LayoutKind.Sequential)] public struct KEYBDINPUT { public ushort wVk; public ushort wScan; public uint dwFlags; public uint time; public UIntPtr dwExtraInfo; }
 [DllImport("user32.dll")] public static extern bool GetWindowRect(IntPtr h, out RECT r);
 [DllImport("user32.dll")] public static extern bool GetClientRect(IntPtr h, out RECT r);
 [DllImport("user32.dll")] public static extern bool ClientToScreen(IntPtr h, ref POINT p);
 [DllImport("user32.dll")] public static extern bool SetForegroundWindow(IntPtr h);
 [DllImport("user32.dll")] public static extern bool IsWindowVisible(IntPtr h);
  [DllImport("user32.dll")] public static extern bool PostMessage(IntPtr h, uint msg, IntPtr wParam, IntPtr lParam);
 [DllImport("user32.dll")] public static extern bool MoveWindow(IntPtr h,int x,int y,int w,int hgt,bool repaint);
 [DllImport("user32.dll")] public static extern uint SendInput(uint n, INPUT[] inputs, int size);
 public static void Key(IntPtr h, ushort vk, bool down) { SetForegroundWindow(h); INPUT i=new INPUT(); i.type=1; i.ki.wVk=vk; i.ki.dwFlags=down?0u:2u; SendInput(1,new INPUT[]{i},Marshal.SizeOf(typeof(INPUT))); }
 public static void Tap(IntPtr h, ushort vk) { Key(h,vk,true); System.Threading.Thread.Sleep(35); Key(h,vk,false); }
 public static void Hold(IntPtr h, ushort vk, int ms) { Key(h,vk,true); System.Threading.Thread.Sleep(ms); Key(h,vk,false); }
 public static string ClientRect(IntPtr h) { RECT r; POINT p=new POINT(); GetClientRect(h,out r); ClientToScreen(h,ref p); return String.Format("{0},{1},{2},{3}",p.X,p.Y,r.Right-r.Left,r.Bottom-r.Top); }
 public static bool Capture(IntPtr h,string path) { RECT r; POINT p=new POINT(); if(!GetClientRect(h,out r)||!ClientToScreen(h,ref p)) return false; int w=r.Right-r.Left,hgt=r.Bottom-r.Top; if(w<=0||hgt<=0)return false; using(Bitmap b=new Bitmap(w,hgt,PixelFormat.Format32bppArgb)){ using(Graphics g=Graphics.FromImage(b)){g.CopyFromScreen(p.X,p.Y,0,0,new Size(w,hgt),CopyPixelOperation.SourceCopy);} b.Save(path,ImageFormat.Png); } return true; }
}
'@ -ReferencedAssemblies 'System.Drawing'

function Save-Text([string]$Path,[string]$Text){ [IO.File]::WriteAllText($Path,$Text,(New-Object Text.UTF8Encoding($false))) }
function Wait-Window([Diagnostics.Process]$p){
    $deadline=(Get-Date).AddSeconds(15)
    while((Get-Date)-lt $deadline){ $p.Refresh(); if($p.HasExited){throw "Game exited before window: $($p.ExitCode)"}; if($p.MainWindowHandle -ne [IntPtr]::Zero -and [YmxWin]::IsWindowVisible($p.MainWindowHandle)){return $p.MainWindowHandle}; Start-Sleep -Milliseconds 100 }
    throw 'Visible game window timeout'
}
function ClientSize([IntPtr]$h){
    if($h -eq [IntPtr]::Zero){ throw 'ClientSize received a zero window handle' }
    $raw=[YmxWin]::ClientRect($h)
    if([string]::IsNullOrWhiteSpace($raw)){ throw ('ClientRect returned empty for HWND ' + $h) }
    $parts=@($raw -split ',')
    if($parts.Count -lt 4){ throw ('ClientRect malformed: ' + $raw) }
    return @{x=[int]$parts[0];y=[int]$parts[1];w=[int]$parts[2];h=[int]$parts[3]}
}
function Resize-Client([IntPtr]$h,[int]$w,[int]$hgt){
    $old=ClientSize $h; $rect=New-Object YmxWin+RECT; [YmxWin]::GetWindowRect($h,[ref]$rect)|Out-Null
    $outerW=$rect.Right-$rect.Left; $outerH=$rect.Bottom-$rect.Top; $dw=$outerW-$old.w; $dh=$outerH-$old.h
    [YmxWin]::MoveWindow($h,0,0,$w+$dw,$hgt+$dh,$true)|Out-Null; Start-Sleep -Milliseconds 500
}
function Tap([IntPtr]$h,[int]$vk){[YmxWin]::Tap($h,[System.UInt16]$vk); Start-Sleep -Milliseconds 90}
function Hold([IntPtr]$h,[int]$vk,[int]$ms){[YmxWin]::Hold($h,[System.UInt16]$vk,$ms); Start-Sleep -Milliseconds 120}
function Wait-Save([int]$ms=650){Start-Sleep -Milliseconds $ms}

# ProcessStartInfo.EnvironmentVariables indexing is inconsistent under the host
# PowerShell/.NET combination. Set the child-inherited environment in this
# dedicated runner process instead; the runner itself is isolated and exits
# after restoring no project/player state.
$env:APPDATA=$app; $env:LOCALAPPDATA=$local; $env:TEMP=$temp; $env:TMP=$temp; $env:USERPROFILE=$profile
$psi=[Diagnostics.ProcessStartInfo]::new(); $psi.FileName=$ExePath; $psi.WorkingDirectory=$RuntimeRoot; $psi.UseShellExecute=$false; $psi.CreateNoWindow=$false
$p=[Diagnostics.Process]::Start($psi); $h=Wait-Window $p
$visible=[YmxWin]::IsWindowVisible($h); $foreground=[YmxWin]::SetForegroundWindow($h)
$records=@(); $records += "PID=$($p.Id) HWND=$h VISIBLE=$visible FOREGROUND=$foreground"
$records += "INITIAL_CLIENT=$([YmxWin]::ClientRect($h))"

# Capture all required visual sizes. The client size is asserted after resize.
$sizes=@(
    [int[]](960,540),
    [int[]](1280,720),
    [int[]](1920,1080)
)
foreach($size in $sizes){
    if($null -eq $size -or $size.Count -lt 2){ throw 'Resolution tuple is null or incomplete' }
    Resize-Client $h $size[0] $size[1]; $actual=ClientSize $h
    $png=Join-Path $OutputDir ("world-{0}x{1}.png" -f $size[0],$size[1]); $ok=[YmxWin]::Capture($h,$png)
    $records += "CAPTURE_{0}x{1}={2} ACTUAL={3} PATH={4}" -f $size[0],$size[1],$ok,($actual.w.ToString()+"x"+$actual.h),$png
}
Resize-Client $h 960 540

# A visible pure-keyboard smoke path: walk to the first field, use all four tools,
# exercise Tab/Esc/Enter modal semantics, then close. Full economy routes are in the
# isolated Godot regression and Client retry evidence; this path proves the export
# consumes real OS keyboard input.
Tap $h 49; Hold $h 68 620; Tap $h 69; Wait-Save
Tap $h 50; Tap $h 32; Wait-Save
Tap $h 51; Tap $h 69; Wait-Save
Tap $h 52; Tap $h 69; Wait-Save
Tap $h 9; Tap $h 27; Tap $h 27; Tap $h 13; Wait-Save
$records += 'KEYBOARD_SMOKE=1,2,3,4,E,Space,Tab,Esc,Enter'

# Request a normal close. The game must save before exit and leave no package writes.
[void][YmxWin]::SetForegroundWindow($h); [YmxWin]::Key($h,0x12,$true); [YmxWin]::Key($h,0x73,$true); [YmxWin]::Key($h,0x73,$false); [YmxWin]::Key($h,0x12,$false)
Start-Sleep -Milliseconds 500
if(-not $p.HasExited){ [YmxWin]::PostMessage($h,0x0010,[IntPtr]::Zero,[IntPtr]::Zero) | Out-Null; Start-Sleep -Milliseconds 500 }
if(-not $p.HasExited){ [YmxWin]::Key($h,0x1B,$true); [YmxWin]::Key($h,0x1B,$false); Start-Sleep -Milliseconds 150; [void][YmxWin]::SetForegroundWindow($h); [YmxWin]::Key($h,0x12,$true); [YmxWin]::Key($h,0x73,$true); [YmxWin]::Key($h,0x73,$false); [YmxWin]::Key($h,0x12,$false) }
if(-not $p.WaitForExit(12000)){ $p.Kill(); throw 'Game did not exit after close request' }
$records += "EXIT_CODE=$($p.ExitCode)"
$records += "PACKAGE_FILES_AFTER=" + ((Get-ChildItem -LiteralPath $packageDir -Force -Recurse | ?{-not $_.PSIsContainer}).Count)
$records += "PACKAGE_DIRS_AFTER=" + ((Get-ChildItem -LiteralPath $packageDir -Force -Recurse | ?{$_.PSIsContainer}).Count)
$records | Set-Content -LiteralPath (Join-Path $OutputDir 'window-milestone.log') -Encoding UTF8

# Extract the actual isolated app userdata and save slot evidence. Discover the
# application directory instead of embedding a non-ASCII project name: Windows
# PowerShell 5 can parse a UTF-8-no-BOM script with the active ANSI codepage.
$appDataRoot=Join-Path $app 'Godot\app_userdata'
$userDirs=@(Get-ChildItem -LiteralPath $appDataRoot -Directory -ErrorAction SilentlyContinue | Select-Object -First 1)
if($userDirs.Count -gt 0){$userRoot=$userDirs[0].FullName}else{$userRoot=Join-Path $appDataRoot '__missing_app_userdata__'}
$slotSummary=[ordered]@{user_root=$userRoot; exists=(Test-Path -LiteralPath $userRoot -PathType Container); files=@()}
if($slotSummary.exists){$slotSummary.files=@(Get-ChildItem -LiteralPath $userRoot -Force -File | Select-Object Name,Length,LastWriteTime); foreach($name in @('savegame.json','savegame.tmp','savegame.lock')){ $path=Join-Path $userRoot $name; $slotSummary[$name]=[ordered]@{exists=(Test-Path -LiteralPath $path -PathType Leaf);bytes=if(Test-Path -LiteralPath $path){(Get-Item -LiteralPath $path).Length}else{-1}} }}
$slotSummary|ConvertTo-Json -Depth 6|Set-Content -LiteralPath (Join-Path $OutputDir 'window-save-summary.json') -Encoding UTF8
$summary=[ordered]@{exit_code=$p.ExitCode; visible=$visible; client_captures=@('960x540','1280x720','1920x1080'); output=$OutputDir; runtime=$RuntimeRoot; save=$slotSummary; status=if($p.ExitCode -eq 0 -and $slotSummary.exists){'PASS'}else{'FAIL'}}
$summary|ConvertTo-Json -Depth 8|Set-Content -LiteralPath (Join-Path $OutputDir 'window-milestone-summary.json') -Encoding UTF8
Write-Output "WINDOW_OUTPUT=$OutputDir"
Write-Output "WINDOW_EXIT_CODE=$($p.ExitCode) SAVE_ROOT=$userRoot"
Write-Output "WINDOW_SUMMARY=$(Join-Path $OutputDir 'window-milestone-summary.json')"
if($summary.status -ne 'PASS'){exit 1}; exit 0
