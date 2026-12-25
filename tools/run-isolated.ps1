[CmdletBinding()]
param(
    [Parameter(Mandatory=$true)]
    [string]$ProjectDir,
    [ValidateSet('check','run','export','script')]
    [string]$Mode = 'check',
    [string]$OutputPath,
    [string]$ScriptPath,
    [string]$EditorPath
)

$ErrorActionPreference = 'Stop'
$projectRoot = [System.IO.Path]::GetFullPath((Join-Path $PSScriptRoot '..'))
$isolatedRoot = [System.IO.Path]::GetFullPath((Join-Path $projectRoot 'build/isolated'))
$ProjectDir = [System.IO.Path]::GetFullPath($ProjectDir)
if (-not $ProjectDir.StartsWith($isolatedRoot + [System.IO.Path]::DirectorySeparatorChar, [System.StringComparison]::OrdinalIgnoreCase)) {
    throw "Godot must run only against a project copy under build/isolated: $isolatedRoot"
}
if (-not (Test-Path -LiteralPath (Join-Path $ProjectDir 'project.godot') -PathType Leaf)) {
    throw "Missing project.godot in isolated project: $ProjectDir"
}
if ([string]::IsNullOrWhiteSpace($EditorPath)) {
    $EditorPath = Join-Path $projectRoot 'build/release-tools/editor-4.8-stable/Godot_v4.8-stable_win64_console.exe'
}
$EditorPath = [System.IO.Path]::GetFullPath($EditorPath)
$editorRoot = [System.IO.Path]::GetFullPath((Join-Path $projectRoot 'build/release-tools/editor-4.8-stable'))
if (-not $EditorPath.StartsWith($editorRoot + [System.IO.Path]::DirectorySeparatorChar, [System.StringComparison]::OrdinalIgnoreCase)) {
    throw "EditorPath must use the project-local portable editor: $editorRoot"
}
if (-not (Test-Path -LiteralPath $EditorPath -PathType Leaf)) { throw "Godot editor not found: $EditorPath" }

$isolatedAppData = Join-Path $ProjectDir '.isolated-appdata'
$isolatedTemp = Join-Path $ProjectDir '.isolated-temp'
$isolatedLogs = Join-Path $ProjectDir '.isolated-logs'
$toolAppData = Join-Path $projectRoot 'build/release-tools/portable-appdata'
New-Item -ItemType Directory -Force -Path $isolatedAppData,$isolatedTemp,$isolatedLogs | Out-Null
$logPath = Join-Path $isolatedLogs ("godot-{0}.log" -f $Mode)
$args = @()
switch ($Mode) {
    'check' {
        $args = @('--headless','--path',$ProjectDir,'--editor','--quit','--log-file',$logPath)
    }
    'run' {
        $args = @('--path',$ProjectDir,'--log-file',$logPath)
    }
    'export' {
        if ([string]::IsNullOrWhiteSpace($OutputPath)) {
            $OutputPath = Join-Path $ProjectDir 'build/windows/An-Acre-of-Ease-v0.1.0-win64.exe'
        } else {
            $OutputPath = [System.IO.Path]::GetFullPath($OutputPath)
        }
        $projectBuildRoot = [System.IO.Path]::GetFullPath((Join-Path $ProjectDir 'build'))
        if (-not $OutputPath.StartsWith($projectBuildRoot + [System.IO.Path]::DirectorySeparatorChar, [System.StringComparison]::OrdinalIgnoreCase)) {
            throw "Export output must remain inside isolated project build/: $projectBuildRoot"
        }
        New-Item -ItemType Directory -Force -Path (Split-Path -Parent $OutputPath) | Out-Null
        $args = @('--headless','--path',$ProjectDir,'--export-release','Windows Desktop',$OutputPath,'--log-file',$logPath)
    }
    'script' {
        if ([string]::IsNullOrWhiteSpace($ScriptPath) -or -not $ScriptPath.StartsWith('res://', [System.StringComparison]::OrdinalIgnoreCase) -or $ScriptPath.Contains('..')) {
            throw 'ScriptPath must be a project-relative res:// path without ..'
        }
        $args = @('--headless','--path',$ProjectDir,'--script',$ScriptPath,'--log-file',$logPath)
    }
}

$oldAppData = $env:APPDATA
$oldLocalAppData = $env:LOCALAPPDATA
$oldTemp = $env:TEMP
$oldTmp = $env:TMP
$effectiveAppData = $isolatedAppData
if ($Mode -eq 'export') {
    $effectiveAppData = $toolAppData
}
try {
    $env:APPDATA = $effectiveAppData
    $env:LOCALAPPDATA = $effectiveAppData
    $env:TEMP = $isolatedTemp
    $env:TMP = $isolatedTemp
    Write-Output "EDITOR=$EditorPath"
    Write-Output "PROJECT=$ProjectDir"
    Write-Output "MODE=$Mode"
    Write-Output "APPDATA=$effectiveAppData"
    Write-Output "LOG=$logPath"
    & $EditorPath @args
    $exitCode = $LASTEXITCODE
} finally {
    $env:APPDATA = $oldAppData
    $env:LOCALAPPDATA = $oldLocalAppData
    $env:TEMP = $oldTemp
    $env:TMP = $oldTmp
}
$observedErrors = @()
if (Test-Path -LiteralPath $logPath -PathType Leaf) {
    $observedErrors = @(Select-String -LiteralPath $logPath -Pattern 'SCRIPT ERROR:|Compile Error:|Failed to load script' | ForEach-Object { $_.Line })
}
if ($observedErrors.Count -gt 0) {
    Write-Output "SCRIPT_ERRORS=$($observedErrors.Count)"
    $observedErrors | Select-Object -First 20 | ForEach-Object { Write-Output "SCRIPT_ERROR_LINE=$_" }
    if ($exitCode -eq 0) {
        $exitCode = 1
    }
}
Write-Output "EXIT_CODE=$exitCode"
exit $exitCode
