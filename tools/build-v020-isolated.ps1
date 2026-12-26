[CmdletBinding()]
param(
    [string]$ConfigSource,
    [string]$Destination,
    [switch]$Export,
    [string]$EditorPath
)

$ErrorActionPreference = 'Stop'
$projectRoot = [System.IO.Path]::GetFullPath((Join-Path $PSScriptRoot '..'))
$isolatedRoot = [System.IO.Path]::GetFullPath((Join-Path $projectRoot 'build/isolated'))
$editorRoot = [System.IO.Path]::GetFullPath((Join-Path $projectRoot 'build/release-tools/editor-4.8-stable'))
$configTemplateRoot = [System.IO.Path]::GetFullPath((Join-Path $projectRoot 'tools/v020'))
$templateSourceRoot = [System.IO.Path]::GetFullPath((Join-Path $projectRoot 'build/release-tools/portable-appdata/Godot/export_templates/4.8.stable'))
$expectedProjectHash = 'D93813EDCEB06E6EDD990EBBF8DABA8329442D6B4F1F91972126DFFC9006576B'
$expectedExportHash = 'FE081CD0B9B7587B81FA91AB14C353E25AE66584D72B7DA780D43A9C4FE76EE8'
$expectedR2ExeHash = '24A683FA06058FE2CC99A98ABCD3F5851E6A57EEF9281636E7F70B91A1C66E7F'
$expectedR2PckHash = '424C3B54427B595D0AE05C92720A967F95C5563FAFD37F23BE3A98519BFD82AA'
$secretToken = ([string][char]0x5bc6) + ([string][char]0x94a5)

function Resolve-ExistingFullPath([string]$Path, [string]$Label) {
    if ([string]::IsNullOrWhiteSpace($Path)) { throw "$Label is required" }
    $full = [System.IO.Path]::GetFullPath($Path)
    if (-not (Test-Path -LiteralPath $full)) { throw "$Label not found: $full" }
    return $full
}

function Assert-UnderRoot([string]$Path, [string]$Root, [string]$Label) {
    $fullPath = [System.IO.Path]::GetFullPath($Path)
    $fullRoot = [System.IO.Path]::GetFullPath($Root)
    $prefix = $fullRoot.TrimEnd([System.IO.Path]::DirectorySeparatorChar, [System.IO.Path]::AltDirectorySeparatorChar) + [System.IO.Path]::DirectorySeparatorChar
    if (-not $fullPath.StartsWith($prefix, [System.StringComparison]::OrdinalIgnoreCase)) {
        throw ("{0} must remain under {1}: {2}" -f $Label, $fullRoot, $fullPath)
    }
    return $fullPath
}

function Get-Sha256([string]$Path) {
    return (Get-FileHash -LiteralPath $Path -Algorithm SHA256).Hash.ToUpperInvariant()
}

function Get-NormalizedTextSha256([string]$Path) {
    $text = [System.IO.File]::ReadAllText($Path, [System.Text.Encoding]::UTF8)
    $normalized = $text.Replace("`r`n", "`n").Replace("`r", "`n")
    $utf8NoBom = New-Object System.Text.UTF8Encoding($false)
    $sha = [System.Security.Cryptography.SHA256]::Create()
    try {
        return [System.BitConverter]::ToString($sha.ComputeHash($utf8NoBom.GetBytes($normalized))).Replace('-', '').ToUpperInvariant()
    } finally {
        $sha.Dispose()
    }
}

function Get-ActionBlock([string]$Text, [string]$Name) {
    $pattern = '(?ms)^' + [regex]::Escape($Name) + '=\{.*?^\}'
    $match = [regex]::Match($Text, $pattern)
    if (-not $match.Success) { throw "Missing InputMap action: $Name" }
    return [string]$match.Value
}

function Emit-Checks([System.Collections.IDictionary]$Checks, [string]$Prefix) {
    $failures = 0
    foreach ($entry in $Checks.GetEnumerator()) {
        $value = [bool]$entry.Value
        if (-not $value) { $failures++ }
        Write-Output ("{0}{1}={2}" -f $Prefix, $entry.Key, $value)
    }
    Write-Output ("{0}CHECK_COUNT={1}" -f $Prefix, $Checks.Count)
    Write-Output ("{0}CHECK_FAILURES={1}" -f $Prefix, $failures)
    $script:lastCheckFailures = $failures
}

New-Item -ItemType Directory -Force -Path $isolatedRoot | Out-Null

$rootProject = Join-Path $projectRoot 'project.godot'
$rootExport = Join-Path $projectRoot 'export_presets.cfg'
$r2Root = Join-Path $projectRoot 'build/release-v0.1.0-r2-20261225-225327-be32f2e5'
$r2Exe = Join-Path $r2Root 'An-Acre-of-Ease-v0.1.0-win64.exe'
$r2Pck = Join-Path $r2Root 'An-Acre-of-Ease-v0.1.0-win64.pck'
if (-not (Test-Path -LiteralPath $rootProject -PathType Leaf)) { throw "Missing root project.godot: $rootProject" }
if (-not (Test-Path -LiteralPath $rootExport -PathType Leaf)) { throw "Missing root export_presets.cfg: $rootExport" }
$rootProjectHash = Get-NormalizedTextSha256 $rootProject
$rootExportHash = Get-NormalizedTextSha256 $rootExport
$rootBaselineChecks = [ordered]@{
    ROOT_PROJECT_HASH = ($rootProjectHash -eq $expectedProjectHash)
    ROOT_EXPORT_HASH = ($rootExportHash -eq $expectedExportHash)
}
Emit-Checks $rootBaselineChecks 'BASELINE_'
$baselineFailures = $lastCheckFailures
if ($baselineFailures -ne 0) { throw 'Frozen root project/export configuration integrity check failed; refusing to stage v0.2.' }

$r2Present = Test-Path -LiteralPath $r2Root -PathType Container
$r2Files = @()
$r2Dirs = @()
$r2BadFiles = @()
$r2Checks = [ordered]@{}
if ($r2Present) {
    $r2Files = @(Get-ChildItem -LiteralPath $r2Root -File -Recurse)
    $r2Dirs = @(Get-ChildItem -LiteralPath $r2Root -Directory -Recurse)
    $r2AllowedNames = @('An-Acre-of-Ease-v0.1.0-win64.exe','An-Acre-of-Ease-v0.1.0-win64.pck','README.md','MANIFEST-SHA256.txt')
    $r2BadFiles = @($r2Files | Where-Object { $r2AllowedNames -notcontains $_.Name })
    $r2Checks = [ordered]@{
        R2_PRESENT = $true
        R2_EXE_HASH = ((Test-Path -LiteralPath $r2Exe -PathType Leaf) -and ((Get-Sha256 $r2Exe) -eq $expectedR2ExeHash))
        R2_PCK_HASH = ((Test-Path -LiteralPath $r2Pck -PathType Leaf) -and ((Get-Sha256 $r2Pck) -eq $expectedR2PckHash))
        R2_PACKAGE_FILES = ($r2Files.Count -eq 4)
        R2_PACKAGE_DIRS = ($r2Dirs.Count -eq 0)
        R2_FORBIDDEN_FILES = ($r2BadFiles.Count -eq 0)
    }
    Emit-Checks $r2Checks 'BASELINE_'
    $baselineFailures = $lastCheckFailures
    if ($baselineFailures -ne 0) { throw 'Frozen v0.1 R2 package integrity check failed; refusing to stage v0.2.' }
} else {
    Write-Output 'BASELINE_R2_PRESENT=False'
    Write-Output 'BASELINE_R2_STATUS=UNVERIFIED_R2_NOT_PRESENT'
    Write-Output 'BASELINE_R2_CHECK_COUNT=0'
    Write-Output 'BASELINE_R2_CHECK_FAILURES=0'
}

$configProject = $null
$configExport = $null
$configSourceLabel = $null
if ([string]::IsNullOrWhiteSpace($ConfigSource)) {
    $templateProject = Join-Path $configTemplateRoot 'project.godot.in'
    $templateExport = Join-Path $configTemplateRoot 'export_presets.cfg.in'
    if (-not ((Test-Path -LiteralPath $templateProject -PathType Leaf) -and (Test-Path -LiteralPath $templateExport -PathType Leaf))) {
        throw "Tracked v0.2 configuration templates are required: $configTemplateRoot"
    }
    $configProject = $templateProject
    $configExport = $templateExport
    $configSourceLabel = $configTemplateRoot
} else {
    $ConfigSource = Resolve-ExistingFullPath $ConfigSource 'ConfigSource'
    if (Test-Path -LiteralPath (Join-Path $ConfigSource 'project.godot') -PathType Leaf) {
        $ConfigSource = Assert-UnderRoot $ConfigSource $isolatedRoot 'ConfigSource'
        $configProject = Join-Path $ConfigSource 'project.godot'
        $configExport = Join-Path $ConfigSource 'export_presets.cfg'
        $configSourceLabel = $ConfigSource
    } elseif ((Test-Path -LiteralPath (Join-Path $ConfigSource 'project.godot.in') -PathType Leaf) -and (Test-Path -LiteralPath (Join-Path $ConfigSource 'export_presets.cfg.in') -PathType Leaf)) {
        $ConfigSource = Assert-UnderRoot $ConfigSource $projectRoot 'ConfigSource'
        $configProject = Join-Path $ConfigSource 'project.godot.in'
        $configExport = Join-Path $ConfigSource 'export_presets.cfg.in'
        $configSourceLabel = $ConfigSource
    } else {
        throw "ConfigSource lacks project.godot/export_presets.cfg or .in templates: $ConfigSource"
    }
}
if (-not (Test-Path -LiteralPath $configProject -PathType Leaf)) { throw "ConfigSource lacks project template: $configProject" }
if (-not (Test-Path -LiteralPath $configExport -PathType Leaf)) { throw "ConfigSource lacks export template: $configExport" }
$ConfigSource = $configSourceLabel

if ([string]::IsNullOrWhiteSpace($Destination)) {
    $Destination = Join-Path $isolatedRoot ("v020-release-build-" + (Get-Date -Format 'yyyyMMdd-HHmmss-fff'))
} else {
    $Destination = [System.IO.Path]::GetFullPath($Destination)
}
$Destination = Assert-UnderRoot $Destination $isolatedRoot 'Destination'
if (Test-Path -LiteralPath $Destination) { throw "Destination already exists; refusing to overwrite: $Destination" }
New-Item -ItemType Directory -Force -Path $Destination | Out-Null

if ([string]::IsNullOrWhiteSpace($EditorPath)) {
    $EditorPath = Join-Path $editorRoot 'Godot_v4.8-stable_win64_console.exe'
} else {
    $EditorPath = Resolve-ExistingFullPath $EditorPath 'EditorPath'
}
$EditorPath = Assert-UnderRoot $EditorPath $editorRoot 'EditorPath'
if (-not (Test-Path -LiteralPath $EditorPath -PathType Leaf)) { throw "Godot editor not found: $EditorPath" }

$manifest = New-Object System.Collections.ArrayList
Copy-Item -LiteralPath $configProject -Destination (Join-Path $Destination 'project.godot') -Force
Copy-Item -LiteralPath $configExport -Destination (Join-Path $Destination 'export_presets.cfg') -Force
[void]$manifest.Add('project.godot')
[void]$manifest.Add('export_presets.cfg')

function Copy-Whitelist([string]$RelativeRoot, [string[]]$Extensions) {
    $sourceRoot = Join-Path $projectRoot $RelativeRoot
    if (-not (Test-Path -LiteralPath $sourceRoot -PathType Container)) { return }
    Get-ChildItem -LiteralPath $sourceRoot -Recurse -File | ForEach-Object {
        $relative = $_.FullName.Substring($projectRoot.Length + 1)
        if ($relative -match '(^|[\\/])\.preview([\\/]|$)' -or $relative -match ($secretToken + '|\.dsh-acl-recovery([\\/]|$)')) { return }
        if ($Extensions -notcontains $_.Extension.ToLowerInvariant()) { return }
        $target = Join-Path $Destination $relative
        $parent = Split-Path -Parent $target
        New-Item -ItemType Directory -Force -Path $parent | Out-Null
        Copy-Item -LiteralPath $_.FullName -Destination $target -Force
        [void]$manifest.Add($relative)
    }
}

Copy-Whitelist 'game' @('.gd','.tscn','.tres','.res','.json','.png','.webp','.svg')
Copy-Whitelist 'assets/placeholders' @('.png','.webp','.svg','.tres','.res','.json')
$manifestPath = Join-Path $Destination '.isolated-manifest.txt'
@(
    '# Generated by TASK-022-V020-RELEASE-BUILD-BASE; temporary isolated copy only.'
    "created=$(Get-Date -Format o)"
    "source=$projectRoot"
    "config_source=$ConfigSource"
    'include_tests=False'
    'files:'
    ($manifest | Sort-Object)
) | Set-Content -LiteralPath $manifestPath -Encoding UTF8

$projectText = [System.IO.File]::ReadAllText((Join-Path $Destination 'project.godot'), [System.Text.Encoding]::UTF8)
$exportConfigPath = Join-Path $Destination 'export_presets.cfg'
$exportText = [System.IO.File]::ReadAllText($exportConfigPath, [System.Text.Encoding]::UTF8)
$up = Get-ActionBlock $projectText 'move_up'
$down = Get-ActionBlock $projectText 'move_down'
$left = Get-ActionBlock $projectText 'move_left'
$right = Get-ActionBlock $projectText 'move_right'
$interact = Get-ActionBlock $projectText 'interact_action'
$ledger = Get-ActionBlock $projectText 'ledger_toggle'
$configChecks = [ordered]@{
    V020_VERSION = ($projectText -match 'config/version="0\.2\.0"')
    WORLDMAIN_ENTRY = ($projectText -match 'run/main_scene="res://game/scenes/WorldMain\.tscn"')
    WORLDMAIN_PRESENT = (Test-Path -LiteralPath (Join-Path $Destination 'game/scenes/WorldMain.tscn') -PathType Leaf)
    W_KEY = ($up -match 'physical_keycode":87')
    A_KEY = ($left -match 'physical_keycode":65')
    S_KEY = ($down -match 'physical_keycode":83')
    D_KEY = ($right -match 'physical_keycode":68')
    ARROW_UP = ($up -match 'keycode":4194320')
    ARROW_DOWN = ($down -match 'keycode":4194322')
    ARROW_LEFT = ($left -match 'keycode":4194319')
    ARROW_RIGHT = ($right -match 'keycode":4194321')
    E_KEY = ($interact -match 'physical_keycode":69')
    SPACE_KEY = ($interact -match 'physical_keycode":32')
    TAB_KEY = ($ledger -match 'keycode":4194306')
    WRONG_TAB_ABSENT = (-not ($ledger -match 'keycode":4194308'))
    EXPORT_WINDOWS = ($exportText -match 'name="Windows Desktop"')
    EXPORT_X64 = ($exportText -match 'binary_format/architecture="x86_64"')
    EXPORT_PATH = ($exportText -match 'export_path="build/windows/An-Acre-of-Ease-v0\.2\.0-win64\.exe"')
    EXCLUDE_TESTS = ($exportText -match 'tests/\*')
    EXCLUDE_DOCS = ($exportText -match 'docs/\*')
    EXCLUDE_TOOLS = ($exportText -match 'tools/\*')
    EXCLUDE_PREVIEW = ($exportText -match 'assets/placeholders/\.preview/\*')
    EXCLUDE_SECRET = ($exportText -match (([char]0x5bc6) + ([char]0x94a5) + '\.txt'))
    EXCLUDE_ACL = ($exportText -match '\.dsh-acl-recovery/\*')
    EXCLUDE_MANIFEST = ($exportText -match '\.isolated-manifest\.txt')
}
Emit-Checks $configChecks 'CONFIG_'
$configFailures = $lastCheckFailures
if ($configFailures -ne 0) { throw 'v0.2 isolated configuration preflight failed.' }

$runtimeRoot = Join-Path $isolatedRoot ('.v020-runtime-' + ([guid]::NewGuid().ToString('N')))
$appData = Join-Path $runtimeRoot 'APPDATA'
$localAppData = Join-Path $runtimeRoot 'LOCALAPPDATA'
$temp = Join-Path $runtimeRoot 'TEMP'
$logs = Join-Path $runtimeRoot 'logs'
$templateTargetRoot = Join-Path $appData 'Godot/export_templates/4.8.stable'
if (-not (Test-Path -LiteralPath $templateSourceRoot -PathType Container)) { throw "Export template source not found: $templateSourceRoot" }
$templateNames = @('version.txt','windows_debug_x86_64.exe','windows_release_x86_64.exe')
foreach ($templateName in $templateNames) {
    $templateSource = Join-Path $templateSourceRoot $templateName
    if (-not (Test-Path -LiteralPath $templateSource -PathType Leaf)) { throw "Required export template missing: $templateSource" }
}
New-Item -ItemType Directory -Force -Path $appData,$localAppData,$temp,$logs,$templateTargetRoot | Out-Null
foreach ($templateName in $templateNames) {
    Copy-Item -LiteralPath (Join-Path $templateSourceRoot $templateName) -Destination (Join-Path $templateTargetRoot $templateName) -Force
}
$checkLog = Join-Path $logs 'godot-check.log'
$oldAppData = $env:APPDATA
$oldLocalAppData = $env:LOCALAPPDATA
$oldTemp = $env:TEMP
$oldTmp = $env:TMP
$checkExit = 1
try {
    $env:APPDATA = $appData
    $env:LOCALAPPDATA = $localAppData
    $env:TEMP = $temp
    $env:TMP = $temp
    Write-Output "EDITOR=$EditorPath"
    Write-Output "PROJECT=$Destination"
    Write-Output "CONFIG_SOURCE=$ConfigSource"
    Write-Output "CHECK_LOG=$checkLog"
    & $EditorPath '--headless' '--path' $Destination '--editor' '--quit' '--log-file' $checkLog
    $checkExit = $LASTEXITCODE
} finally {
    $env:APPDATA = $oldAppData
    $env:LOCALAPPDATA = $oldLocalAppData
    $env:TEMP = $oldTemp
    $env:TMP = $oldTmp
}
$scriptErrors = @()
if (Test-Path -LiteralPath $checkLog -PathType Leaf) {
    $scriptErrors = @(Select-String -LiteralPath $checkLog -Pattern 'SCRIPT ERROR:|Compile Error:|Failed to load script' | ForEach-Object { $_.Line })
}
if ($scriptErrors.Count -gt 0) {
    Write-Output "SCRIPT_ERRORS=$($scriptErrors.Count)"
    $scriptErrors | Select-Object -First 20 | ForEach-Object { Write-Output "SCRIPT_ERROR_LINE=$_" }
    if ($checkExit -eq 0) { $checkExit = 1 }
}
Write-Output "GODOT_CHECK_EXIT=$checkExit"
if ($checkExit -ne 0) { throw 'Godot v0.2 isolated preflight failed.' }

if (-not $Export) {
    Write-Output 'EXPORT_REQUESTED=False'
    Write-Output "ISOLATED_PROJECT=$Destination"
    Write-Output "MANIFEST=$manifestPath"
    exit 0
}

$outputPath = Join-Path $Destination 'build/windows/An-Acre-of-Ease-v0.2.0-win64.exe'
New-Item -ItemType Directory -Force -Path (Split-Path -Parent $outputPath) | Out-Null
$exportLog = Join-Path $logs 'godot-export.log'
$exportExit = 1
try {
    $env:APPDATA = $appData
    $env:LOCALAPPDATA = $localAppData
    $env:TEMP = $temp
    $env:TMP = $temp
    & $EditorPath '--headless' '--path' $Destination '--export-release' 'Windows Desktop' $outputPath '--log-file' $exportLog
    $exportExit = $LASTEXITCODE
} finally {
    $env:APPDATA = $oldAppData
    $env:LOCALAPPDATA = $oldLocalAppData
    $env:TEMP = $oldTemp
    $env:TMP = $oldTmp
}
Write-Output "GODOT_EXPORT_EXIT=$exportExit"
if ($exportExit -ne 0) { throw 'Godot v0.2 isolated export failed.' }

$packageRoot = Split-Path -Parent $outputPath
$pckPath = Join-Path $packageRoot 'An-Acre-of-Ease-v0.2.0-win64.pck'
$whitelistPath = Join-Path $Destination 'v020-package-whitelist.txt'
@(
    '# TASK-022-V020-RELEASE-BUILD-BASE package whitelist; applies to the exported package directory only.'
    'allowed_files=An-Acre-of-Ease-v0.2.0-win64.exe,An-Acre-of-Ease-v0.2.0-win64.pck'
    'allowed_directories=none'
    ("forbidden_patterns=tests,docs,tools,.preview,{0},.dsh-acl-recovery,.isolated,logs,tmp,lock" -f $secretToken)
    'package_scope=build/windows'
) | Set-Content -LiteralPath $whitelistPath -Encoding UTF8
$packageFiles = @(Get-ChildItem -LiteralPath $packageRoot -File -Recurse)
$packageDirs = @(Get-ChildItem -LiteralPath $packageRoot -Directory -Recurse)
$packageAllowed = @('An-Acre-of-Ease-v0.2.0-win64.exe','An-Acre-of-Ease-v0.2.0-win64.pck')
$packageBad = @($packageFiles | Where-Object { $packageAllowed -notcontains $_.Name })
$packageForbiddenPattern = '(?i)(tests|docs|tools|\.preview|' + [regex]::Escape($secretToken) + '|\.dsh-acl-recovery|\.isolated|logs?|tmp|lock)'
$packageForbidden = @($packageFiles | Where-Object { $_.FullName.Substring($packageRoot.Length + 1) -match $packageForbiddenPattern })
if (-not (Test-Path -LiteralPath $outputPath -PathType Leaf)) { throw "Export EXE missing: $outputPath" }
if (-not (Test-Path -LiteralPath $pckPath -PathType Leaf)) { throw "Export PCK missing: $pckPath" }
$packageChecks = [ordered]@{
    FILE_COUNT = ($packageFiles.Count -eq 2)
    DIR_COUNT = ($packageDirs.Count -eq 0)
    BAD_FILE_COUNT = ($packageBad.Count -eq 0)
    FORBIDDEN_MATCH_COUNT = ($packageForbidden.Count -eq 0)
    EXE_PRESENT = (Test-Path -LiteralPath $outputPath -PathType Leaf)
    PCK_PRESENT = (Test-Path -LiteralPath $pckPath -PathType Leaf)
}
Emit-Checks $packageChecks 'PACKAGE_'
$packageFailures = $lastCheckFailures
$exeHash = Get-Sha256 $outputPath
$pckHash = Get-Sha256 $pckPath
$buildManifest = Join-Path $Destination 'v020-build-manifest-sha256.txt'
@(
    '# TASK-022-V020-RELEASE-BUILD-BASE isolated development package; not a final release.'
    "project=$Destination"
    "config_source=$ConfigSource"
    "godot=4.8.stable.official.6b1d9928d"
    "exe=$(Split-Path -Leaf $outputPath)"
    "exe_sha256=$exeHash"
    "exe_bytes=$((Get-Item -LiteralPath $outputPath).Length)"
    "pck=$(Split-Path -Leaf $pckPath)"
    "pck_sha256=$pckHash"
    "pck_bytes=$((Get-Item -LiteralPath $pckPath).Length)"
    "package_file_count=$($packageFiles.Count)"
    "package_directory_count=$($packageDirs.Count)"
    "package_forbidden_match_count=$($packageForbidden.Count)"
    'pck_internal_resource_scan=not_run'
    "runtime_root=$runtimeRoot"
    'qa_scope=preflight_and_export_only; not a full milestone regression or final package'
) | Set-Content -LiteralPath $buildManifest -Encoding UTF8
Write-Output "EXE_SHA256=$exeHash"
Write-Output "PCK_SHA256=$pckHash"
Write-Output "PACKAGE_MANIFEST=$buildManifest"
Write-Output "PACKAGE_WHITELIST=$whitelistPath"
Write-Output "ISOLATED_PROJECT=$Destination"
if ($packageFailures -ne 0) { throw 'Exported package directory whitelist check failed.' }
exit 0
