[CmdletBinding()]
param(
    [Parameter(Mandatory = $true)]
    [string]$ProjectDir,
    [string]$EditorPath,
    [string]$R2Path
)

$ErrorActionPreference = 'Stop'
$sourceRoot = [System.IO.Path]::GetFullPath((Join-Path $PSScriptRoot '..\..'))
$isolatedRoot = [System.IO.Path]::GetFullPath((Join-Path $sourceRoot 'build\isolated'))
$ProjectDir = [System.IO.Path]::GetFullPath($ProjectDir)
if (-not $ProjectDir.StartsWith($isolatedRoot + [System.IO.Path]::DirectorySeparatorChar, [System.StringComparison]::OrdinalIgnoreCase)) {
    throw "ProjectDir must be under build/isolated: $isolatedRoot"
}
if (-not (Test-Path -LiteralPath (Join-Path $ProjectDir 'project.godot') -PathType Leaf)) {
    throw "Missing project.godot: $ProjectDir"
}
if ([string]::IsNullOrWhiteSpace($EditorPath)) {
    $EditorPath = Join-Path $sourceRoot 'build\release-tools\editor-4.8-stable\Godot_v4.8-stable_win64_console.exe'
}
$EditorPath = [System.IO.Path]::GetFullPath($EditorPath)
$editorRoot = [System.IO.Path]::GetFullPath((Join-Path $sourceRoot 'build\release-tools\editor-4.8-stable'))
if (-not $EditorPath.StartsWith($editorRoot + [System.IO.Path]::DirectorySeparatorChar, [System.StringComparison]::OrdinalIgnoreCase)) {
    throw "EditorPath must use the project-local portable editor: $editorRoot"
}
if (-not (Test-Path -LiteralPath $EditorPath -PathType Leaf)) {
    throw "Godot editor not found: $EditorPath"
}
if ([string]::IsNullOrWhiteSpace($R2Path)) {
    $R2Path = Join-Path $sourceRoot 'build\release-v0.1.0-r2-20261225-225327-be32f2e5'
}
$R2Path = [System.IO.Path]::GetFullPath($R2Path)
if (-not (Test-Path -LiteralPath $R2Path -PathType Container)) {
    throw "R2 package directory not found: $R2Path"
}
if ($ProjectDir.StartsWith($R2Path + [System.IO.Path]::DirectorySeparatorChar, [System.StringComparison]::OrdinalIgnoreCase) -or
    $R2Path.StartsWith($ProjectDir + [System.IO.Path]::DirectorySeparatorChar, [System.StringComparison]::OrdinalIgnoreCase)) {
    throw 'v0.2 isolated project and v0.1 R2 package must not overlap'
}

$projectText = Get-Content -LiteralPath (Join-Path $ProjectDir 'project.godot') -Raw -Encoding UTF8
if ($projectText -notmatch '(?m)^config/version="0\.2\.0"') { throw 'Project is not v0.2.0' }
if ($projectText -notmatch '(?m)^run/main_scene="res://game/scenes/WorldMain\.tscn"') { throw 'WorldMain is not the main scene' }
$scriptPath = Join-Path $ProjectDir 'tests\qa\run_v020_qa.gd'
if (-not (Test-Path -LiteralPath $scriptPath -PathType Leaf)) { throw "Missing QA script in isolated project: $scriptPath" }

function Get-PackageFingerprint([string]$Path) {
    $allowed = @('An-Acre-of-Ease-v0.1.0-win64.exe', 'An-Acre-of-Ease-v0.1.0-win64.pck', 'README.md', 'MANIFEST-SHA256.txt')
    $entries = @(Get-ChildItem -LiteralPath $Path -Force -Recurse)
    $files = @($entries | Where-Object { -not $_.PSIsContainer })
    $dirs = @($entries | Where-Object { $_.PSIsContainer })
    $bad = @($entries | Where-Object {
        ($_.DirectoryName -cne $Path) -or
        ($allowed -cnotcontains $_.Name) -or
        ($_.Attributes -band [IO.FileAttributes]::ReparsePoint)
    })
    $rows = @()
    foreach ($file in ($files | Sort-Object Name)) {
        $rows += [PSCustomObject]@{
            name = $file.Name
            bytes = [int64]$file.Length
            sha256 = (Get-FileHash -LiteralPath $file.FullName -Algorithm SHA256).Hash.ToLowerInvariant()
        }
    }
    [PSCustomObject]@{
        file_count = $files.Count
        dir_count = $dirs.Count
        bad_count = $bad.Count
        rows = $rows
    }
}

function Assert-R2([object]$Fingerprint) {
    if ($Fingerprint.file_count -ne 4 -or $Fingerprint.dir_count -ne 0 -or $Fingerprint.bad_count -ne 0) {
        throw "R2 package is not a clean four-file directory"
    }
    $exe = @($Fingerprint.rows | Where-Object name -eq 'An-Acre-of-Ease-v0.1.0-win64.exe')[0]
    $pck = @($Fingerprint.rows | Where-Object name -eq 'An-Acre-of-Ease-v0.1.0-win64.pck')[0]
    if ($null -eq $exe -or $exe.bytes -ne 104403968 -or
        $exe.sha256 -ne '24a683fa06058fe2cc99a98abcd3f5851e6a57eef9281636e7f70b91a1c66e7f') {
        throw 'R2 EXE size or hash mismatch'
    }
    if ($null -eq $pck -or $pck.bytes -ne 148092 -or
        $pck.sha256 -ne '424c3b54427b595d0ae05c92720a967f95c5563fafd37f23be3a98519bfd82aa') {
        throw 'R2 PCK size or hash mismatch'
    }
}

$beforeR2 = Get-PackageFingerprint $R2Path
Assert-R2 $beforeR2
$runId = '{0}-{1}' -f (Get-Date -Format 'yyyyMMdd-HHmmss'), ([guid]::NewGuid().ToString('N').Substring(0, 10))
$outputRoot = Join-Path $ProjectDir ('.v020-qa-output-' + $runId)
New-Item -ItemType Directory -Path $outputRoot -Force | Out-Null
$appData = Join-Path $outputRoot 'APPDATA'
$localAppData = Join-Path $outputRoot 'LOCALAPPDATA'
$temp = Join-Path $outputRoot 'TEMP'
$userProfile = Join-Path $outputRoot 'USERPROFILE'
$logs = Join-Path $outputRoot 'logs'
New-Item -ItemType Directory -Path $appData, $localAppData, $temp, $userProfile, $logs -Force | Out-Null
$logPath = Join-Path $logs 'godot-v020-qa.log'
$consolePath = Join-Path $logs 'godot-v020-console.log'
$stderrPath = Join-Path $logs 'godot-v020-stderr.log'
$reportPath = Join-Path $outputRoot 'v020-qa-summary.json'

$oldEnvironment = @{}
foreach ($name in @('APPDATA', 'LOCALAPPDATA', 'TEMP', 'TMP', 'USERPROFILE')) {
    $oldEnvironment[$name] = [Environment]::GetEnvironmentVariable($name)
}
$exitCode = 1
$scriptErrors = @()
$otherErrors = @()
try {
    $env:APPDATA = $appData
    $env:LOCALAPPDATA = $localAppData
    $env:TEMP = $temp
    $env:TMP = $temp
    $env:USERPROFILE = $userProfile
    $args = @('--headless', '--path', $ProjectDir, '--script', 'res://tests/qa/run_v020_qa.gd', '--log-file', $logPath)
    $savedErrorActionPreference = $ErrorActionPreference
    try {
        # Godot emits a known root-certificate warning on stderr. Capture it as
        # evidence instead of letting PowerShell turn the native stderr stream
        # into a runner exception.
        $ErrorActionPreference = 'Continue'
        & $EditorPath @args > $consolePath 2> $stderrPath
        $exitCode = $LASTEXITCODE
    }
    finally {
        $ErrorActionPreference = $savedErrorActionPreference
    }
}
finally {
    foreach ($name in @('APPDATA', 'LOCALAPPDATA', 'TEMP', 'TMP', 'USERPROFILE')) {
        [Environment]::SetEnvironmentVariable($name, $oldEnvironment[$name])
    }
}

$logTexts = @()
foreach ($path in @($logPath, $consolePath, $stderrPath)) {
    if (Test-Path -LiteralPath $path -PathType Leaf) {
        $logTexts += Get-Content -LiteralPath $path -Raw -Encoding UTF8
    }
}
foreach ($text in $logTexts) {
    foreach ($line in ($text -split "`r?`n")) {
        if ([string]::IsNullOrWhiteSpace($line)) { continue }
        # Windows PowerShell wraps the known Godot CA warning on stderr as a
        # NativeCommandError, sometimes truncating the phrase. The engine log
        # and console still retain the complete warning for evidence.
        if ($line -match '(?i)(root certificate store|Failed t.{0,24}tificate store|NativeCommandError|CategoryInfo: NotSpecified|FullyQualifiedErrorId: NativeCommandError)') {
            continue
        }
        if ($line -match '(?i)(SCRIPT ERROR:|Parse Error:|Compile Error:|Failed to load script|ERROR: Failed to load)') {
            $scriptErrors += $line
        }
        elseif ($line -match '(?i)ERROR:') {
            $otherErrors += $line
        }
    }
}
$afterR2 = Get-PackageFingerprint $R2Path
$r2Unchanged = ($beforeR2 | ConvertTo-Json -Compress) -ceq ($afterR2 | ConvertTo-Json -Compress)
$report = [ordered]@{
    task = 'TASK-022-V020-QA-PREP'
    version = 'v0.2.0'
    context_revision = 10
    project = $ProjectDir
    output = $outputRoot
    command = "$EditorPath --headless --path $ProjectDir --script res://tests/qa/run_v020_qa.gd --log-file $logPath"
    godot_exit_code = $exitCode
    script_error_count = @($scriptErrors).Count
    other_error_count = @($otherErrors).Count
    known_root_certificate_warning_allowed = $true
    r2_path = $R2Path
    r2_before = $beforeR2
    r2_after = $afterR2
    r2_unchanged = $r2Unchanged
    appdata = $appData
    localappdata = $localAppData
    temp = $temp
    logs = $logs
    status = if ($exitCode -eq 0 -and @($scriptErrors).Count -eq 0 -and @($otherErrors).Count -eq 0 -and $r2Unchanged) { 'PASS' } else { 'FAIL' }
}
$report | ConvertTo-Json -Depth 8 | Set-Content -LiteralPath $reportPath -Encoding UTF8
Write-Output "QA_OUTPUT=$outputRoot"
Write-Output "R2_PACKAGE_FILES=$($beforeR2.file_count) R2_PACKAGE_DIRS=$($beforeR2.dir_count) R2_FORBIDDEN=$($beforeR2.bad_count)"
Write-Output "R2_EXE_SHA256=$(($beforeR2.rows | Where-Object name -eq 'An-Acre-of-Ease-v0.1.0-win64.exe').sha256)"
Write-Output "R2_PCK_SHA256=$(($beforeR2.rows | Where-Object name -eq 'An-Acre-of-Ease-v0.1.0-win64.pck').sha256)"
Write-Output "GODOT_EXIT_CODE=$exitCode SCRIPT_ERRORS=$(@($scriptErrors).Count) OTHER_ERRORS=$(@($otherErrors).Count)"
Write-Output "R2_UNCHANGED=$r2Unchanged"
Write-Output "SUMMARY=$reportPath"
if ($report.status -ne 'PASS') { exit 1 }
exit 0
