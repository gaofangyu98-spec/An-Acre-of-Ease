[CmdletBinding()]
param()

$ErrorActionPreference = 'Stop'
$projectRoot = [System.IO.Path]::GetFullPath((Join-Path $PSScriptRoot '..'))
$toolRoot = Join-Path $projectRoot 'build/release-tools'
$editorArchive = Join-Path $toolRoot 'Godot_v4.8-stable_win64.exe.zip'
$templateArchive = Join-Path $toolRoot 'Godot_v4.8-stable_export_templates.tpz'
$editorExe = Join-Path $toolRoot 'editor-4.8-stable/Godot_v4.8-stable_win64_console.exe'
$templateRoot = Join-Path $toolRoot 'portable-appdata/Godot/export_templates/4.8.stable'
$expectedEditorHash = 'a7e86c1dcbf8a1846f5f26c3d35a2bdd222459b5fc74c52f13f4422941e38001'
$expectedTemplateHash = 'b8469c093e25fab3b78c8e3e12474cd962550116ba363eac7bb83adc9c730c78'

function Check-Hash([string]$Path, [string]$Expected) {
    if (-not (Test-Path -LiteralPath $Path -PathType Leaf)) { throw "MISSING=$Path" }
    $actual = (Get-FileHash -Algorithm SHA256 -LiteralPath $Path).Hash.ToLowerInvariant()
    if ($actual -ne $Expected) { throw "HASH_MISMATCH=$Path expected=$Expected actual=$actual" }
    Write-Output "HASH_OK=$Path"
}

Check-Hash $editorArchive $expectedEditorHash
Check-Hash $templateArchive $expectedTemplateHash
if (-not (Test-Path -LiteralPath $editorExe -PathType Leaf)) { throw "MISSING_EDITOR=$editorExe" }
$missing = @('windows_debug_x86_64.exe','windows_release_x86_64.exe') | Where-Object { -not (Test-Path -LiteralPath (Join-Path $templateRoot $_) -PathType Leaf) }
if (@($missing).Count -gt 0) { throw "MISSING_TEMPLATES=$($missing -join ',')" }
$oldAppData = $env:APPDATA
$oldLocalAppData = $env:LOCALAPPDATA
try {
    $env:APPDATA = Join-Path $toolRoot 'portable-appdata'
    $env:LOCALAPPDATA = $env:APPDATA
    $version = (& $editorExe --version 2>&1 | Out-String).Trim()
} finally {
    $env:APPDATA = $oldAppData
    $env:LOCALAPPDATA = $oldLocalAppData
}
Write-Output "EDITOR=$editorExe"
Write-Output "VERSION=$version"
Write-Output "TEMPLATES=$templateRoot"
Write-Output 'TOOLCHAIN_STATUS=verified'
