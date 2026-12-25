[CmdletBinding()]
param(
    [string]$ToolRoot
)

$ErrorActionPreference = 'Stop'
$projectRoot = [System.IO.Path]::GetFullPath((Join-Path $PSScriptRoot '..'))
$allowedRoot = [System.IO.Path]::GetFullPath((Join-Path $projectRoot 'build/release-tools'))
if ([string]::IsNullOrWhiteSpace($ToolRoot)) {
    $ToolRoot = $allowedRoot
} else {
    $ToolRoot = [System.IO.Path]::GetFullPath($ToolRoot)
}
if ($ToolRoot -ne $allowedRoot) {
    throw "ToolRoot must be the project build/release-tools directory: $allowedRoot"
}

$editorZip = Join-Path $ToolRoot 'Godot_v4.8-stable_win64.exe.zip'
$templateArchive = Join-Path $ToolRoot 'Godot_v4.8-stable_export_templates.tpz'
$editorDir = Join-Path $ToolRoot 'editor-4.8-stable'
$editorExe = Join-Path $editorDir 'Godot_v4.8-stable_win64_console.exe'
$portableAppData = Join-Path $ToolRoot 'portable-appdata'
$templateRoot = Join-Path $portableAppData 'Godot/export_templates/4.8.stable'
$expectedEditorHash = 'a7e86c1dcbf8a1846f5f26c3d35a2bdd222459b5fc74c52f13f4422941e38001'
$expectedTemplateHash = 'b8469c093e25fab3b78c8e3e12474cd962550116ba363eac7bb83adc9c730c78'

function Assert-Hash([string]$Path, [string]$Expected) {
    if (-not (Test-Path -LiteralPath $Path -PathType Leaf)) {
        throw "Missing required archive: $Path"
    }
    $actual = (Get-FileHash -Algorithm SHA256 -LiteralPath $Path).Hash.ToLowerInvariant()
    if ($actual -ne $Expected) {
        throw "SHA-256 mismatch for $Path. Expected $Expected, got $actual"
    }
    Write-Output ("SHA256 OK: {0} ({1} bytes)" -f $Path, (Get-Item -LiteralPath $Path).Length)
}

Assert-Hash $editorZip $expectedEditorHash
Assert-Hash $templateArchive $expectedTemplateHash

if (-not (Test-Path -LiteralPath $editorExe -PathType Leaf)) {
    if (Test-Path -LiteralPath $editorDir) {
        throw "Editor extraction directory exists but console executable is missing: $editorDir"
    }
    New-Item -ItemType Directory -Force -Path $editorDir | Out-Null
    Expand-Archive -LiteralPath $editorZip -DestinationPath $editorDir -Force
}
if (-not (Test-Path -LiteralPath $editorExe -PathType Leaf)) {
    throw "Godot console executable not found after extraction: $editorExe"
}

New-Item -ItemType Directory -Force -Path $templateRoot | Out-Null
$requiredTemplates = @('windows_debug_x86_64.exe', 'windows_release_x86_64.exe')
$missingTemplates = @($requiredTemplates | Where-Object { -not (Test-Path -LiteralPath (Join-Path $templateRoot $_) -PathType Leaf) })
if ($missingTemplates.Count -gt 0) {
    Add-Type -AssemblyName System.IO.Compression.FileSystem
    $archive = [System.IO.Compression.ZipFile]::OpenRead($templateArchive)
    try {
        foreach ($entry in $archive.Entries) {
            if ([string]::IsNullOrWhiteSpace($entry.FullName) -or $entry.FullName.EndsWith('/')) {
                continue
            }
            $relative = $entry.FullName.Replace('/', '\')
            if ($relative.StartsWith('templates\', [System.StringComparison]::OrdinalIgnoreCase)) {
                $relative = $relative.Substring(10)
            }
            if ([string]::IsNullOrWhiteSpace($relative) -or $relative.Contains('..')) {
                throw "Unsafe Export Templates entry: $($entry.FullName)"
            }
            $target = Join-Path $templateRoot $relative
            $parent = Split-Path -Parent $target
            New-Item -ItemType Directory -Force -Path $parent | Out-Null
            if (Test-Path -LiteralPath $target -PathType Leaf) {
                continue
            }
            $inputStream = $entry.Open()
            try {
                $outputStream = [System.IO.File]::Open($target, [System.IO.FileMode]::CreateNew, [System.IO.FileAccess]::Write, [System.IO.FileShare]::None)
                try {
                    $inputStream.CopyTo($outputStream)
                } finally {
                    $outputStream.Dispose()
                }
            } finally {
                $inputStream.Dispose()
            }
        }
    } finally {
        $archive.Dispose()
    }
}

$missingTemplates = @($requiredTemplates | Where-Object { -not (Test-Path -LiteralPath (Join-Path $templateRoot $_) -PathType Leaf) })
if ($missingTemplates.Count -gt 0) {
    throw "Export Templates extraction incomplete: $($missingTemplates -join ', ')"
}

$oldAppData = $env:APPDATA
$oldLocalAppData = $env:LOCALAPPDATA
try {
    $env:APPDATA = $portableAppData
    $env:LOCALAPPDATA = $portableAppData
    $version = (& $editorExe --version 2>&1 | Out-String).Trim()
} finally {
    $env:APPDATA = $oldAppData
    $env:LOCALAPPDATA = $oldLocalAppData
}

Write-Output "EDITOR=$editorExe"
Write-Output "VERSION=$version"
Write-Output "TEMPLATES=$templateRoot"
Write-Output "APPDATA=$portableAppData"
Write-Output 'TOOLCHAIN_STATUS=verified'
