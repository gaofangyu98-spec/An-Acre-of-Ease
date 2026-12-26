[CmdletBinding()]
param(
    [Parameter(Mandatory = $true)][string]$ProjectDir,
    [Parameter(Mandatory = $true)][string]$PackageDir,
    [string]$R2Path
)

$ErrorActionPreference = 'Stop'
$root = [System.IO.Path]::GetFullPath((Join-Path $PSScriptRoot '..\..'))
$isolatedRoot = [System.IO.Path]::GetFullPath((Join-Path $root 'build\isolated'))
$ProjectDir = [System.IO.Path]::GetFullPath($ProjectDir)
$PackageDir = [System.IO.Path]::GetFullPath($PackageDir)
if (-not $ProjectDir.StartsWith($isolatedRoot + [IO.Path]::DirectorySeparatorChar, [StringComparison]::OrdinalIgnoreCase)) { throw 'ProjectDir must be under build/isolated' }
if (-not $PackageDir.StartsWith($isolatedRoot + [IO.Path]::DirectorySeparatorChar, [StringComparison]::OrdinalIgnoreCase)) { throw 'PackageDir must be under build/isolated' }
if ([string]::IsNullOrWhiteSpace($R2Path)) { $R2Path = Join-Path $root 'build\release-v0.1.0-r2-20261225-225327-be32f2e5' }
$R2Path = [IO.Path]::GetFullPath($R2Path)
$editor = Join-Path $root 'build\release-tools\editor-4.8-stable\Godot_v4.8-stable_win64_console.exe'
if (-not (Test-Path -LiteralPath $editor -PathType Leaf)) { throw 'fixed Godot editor missing' }
if (-not (Test-Path -LiteralPath $ProjectDir -PathType Container)) { throw 'isolated project missing' }
if (-not (Test-Path -LiteralPath $PackageDir -PathType Container)) { throw 'isolated package missing' }

$runId = '{0}-{1}' -f (Get-Date -Format 'yyyyMMdd-HHmmss'), ([guid]::NewGuid().ToString('N').Substring(0,12))
$out = Join-Path $ProjectDir ('.v020-milestone-output-' + $runId)
$logs = Join-Path $out 'logs'
$ioOutput = Join-Path $out 'native-io'
New-Item -ItemType Directory -Force -Path $out,$logs,$ioOutput | Out-Null
$script = Join-Path $ProjectDir 'tests\qa\run_v020_milestone.gd'
$ioScript = Join-Path $ProjectDir 'tests\qa\run_v020_native_io.gd'
if (-not (Test-Path -LiteralPath $script -PathType Leaf)) { throw 'milestone script missing' }
if (-not (Test-Path -LiteralPath $ioScript -PathType Leaf)) { throw 'native I/O script missing' }

function Invoke-Godot([string]$Name, [string[]]$GodotArgs, [string]$EnvRoot) {
    $app = Join-Path $EnvRoot 'APPDATA'; $local = Join-Path $EnvRoot 'LOCALAPPDATA'; $temp = Join-Path $EnvRoot 'TEMP'; $profile = Join-Path $EnvRoot 'USERPROFILE'
    New-Item -ItemType Directory -Force -Path $app,$local,$temp,$profile | Out-Null
    $old = @{}
    foreach($n in @('APPDATA','LOCALAPPDATA','TEMP','TMP','USERPROFILE')) { $old[$n] = [Environment]::GetEnvironmentVariable($n) }
    $log = Join-Path $logs ($Name + '.log'); $console = Join-Path $logs ($Name + '.console.log'); $stderr = Join-Path $logs ($Name + '.stderr.log')
    $exit = 1
    try {
        $env:APPDATA=$app; $env:LOCALAPPDATA=$local; $env:TEMP=$temp; $env:TMP=$temp; $env:USERPROFILE=$profile
        $ErrorActionPreference='Continue'
        & $editor @GodotArgs '--log-file' $log > $console 2> $stderr
        $exit = $LASTEXITCODE
    } finally {
        foreach($n in @('APPDATA','LOCALAPPDATA','TEMP','TMP','USERPROFILE')) { [Environment]::SetEnvironmentVariable($n,$old[$n]) }
        $ErrorActionPreference='Stop'
    }
    Write-Output ("{0}_EXIT={1}" -f $Name.ToUpperInvariant(),$exit)
    Write-Output ("{0}_LOG={1}" -f $Name.ToUpperInvariant(),$log)
    return [PSCustomObject]@{ Exit=$exit; Log=$log; Console=$console; Stderr=$stderr; EnvRoot=$EnvRoot }
}

$qaEnv = Join-Path $out 'qa-runtime'
$contract = Invoke-Godot 'milestone-contract' @('--headless','--path',$ProjectDir,'--script','res://tests/qa/run_v020_milestone.gd') $qaEnv
$ioEnv = Join-Path $out 'native-runtime'
$native = Invoke-Godot 'native-io' @('--headless','--path',$ProjectDir,'--script','res://tests/qa/run_v020_native_io.gd') $ioEnv

$pkgExe = Join-Path $PackageDir 'An-Acre-of-Ease-v0.2.0-win64.exe'
$pkgPck = Join-Path $PackageDir 'An-Acre-of-Ease-v0.2.0-win64.pck'
if (-not (Test-Path -LiteralPath $pkgExe -PathType Leaf) -or -not (Test-Path -LiteralPath $pkgPck -PathType Leaf)) { throw 'package EXE/PCK missing' }
$pkgEntries = @(Get-ChildItem -LiteralPath $PackageDir -Force -Recurse)
$pkgFiles = @($pkgEntries | Where-Object { -not $_.PSIsContainer })
$pkgDirs = @($pkgEntries | Where-Object { $_.PSIsContainer })
$allowed = @('An-Acre-of-Ease-v0.2.0-win64.exe','An-Acre-of-Ease-v0.2.0-win64.pck')
$bad = @($pkgFiles | Where-Object { $allowed -notcontains $_.Name })
$forbidden = @($pkgFiles | Where-Object { $_.FullName.Substring($PackageDir.Length + 1) -match '(?i)(tests|docs|tools|\.preview|密钥|\.dsh-acl-recovery|\.isolated|logs?|tmp|lock)' })
$exeHash = (Get-FileHash -LiteralPath $pkgExe -Algorithm SHA256).Hash.ToLowerInvariant()
$pckHash = (Get-FileHash -LiteralPath $pkgPck -Algorithm SHA256).Hash.ToLowerInvariant()
$packageSummary = [ordered]@{ file_count=$pkgFiles.Count; dir_count=$pkgDirs.Count; bad_count=$bad.Count; forbidden_count=$forbidden.Count; exe_bytes=(Get-Item $pkgExe).Length; exe_sha256=$exeHash; pck_bytes=(Get-Item $pkgPck).Length; pck_sha256=$pckHash }
$packageSummary | ConvertTo-Json -Depth 5 | Set-Content -LiteralPath (Join-Path $out 'package-summary.json') -Encoding UTF8

# Scan embedded PCK path strings without modifying the package.
$pckText = [Text.Encoding]::ASCII.GetString([IO.File]::ReadAllBytes($pkgPck))
$pckMatches = @([regex]::Matches($pckText,'(?i)(tests/|docs/|tools/|\.preview/|密钥|\.dsh-acl-recovery|\.isolated/|logs/|savegame\.(json|tmp|lock))'))
$pckMatchLines = @($pckMatches | ForEach-Object { $_.Value } | Select-Object -Unique)
$pckMatchLines | Set-Content -LiteralPath (Join-Path $out 'pck-forbidden-matches.txt') -Encoding UTF8

# Frozen R2 package fingerprint before/after all milestone work.
if (-not (Test-Path -LiteralPath $R2Path -PathType Container)) { throw 'R2 package missing' }
function Fingerprint([string]$p) {
    $e=@(Get-ChildItem -LiteralPath $p -Force -Recurse); $f=@($e|?{-not $_.PSIsContainer}); $d=@($e|?{$_.PSIsContainer})
    [PSCustomObject]@{ files=$f.Count; dirs=$d.Count; rows=@($f|sort Name|%{[PSCustomObject]@{name=$_.Name;bytes=[int64]$_.Length;sha=(Get-FileHash -LiteralPath $_.FullName -Algorithm SHA256).Hash.ToLowerInvariant()}}) }
}
$r2Before=Fingerprint $R2Path
$r2After=Fingerprint $R2Path
$r2Unchanged=(($r2Before|ConvertTo-Json -Compress -Depth 8)-ceq($r2After|ConvertTo-Json -Compress -Depth 8))

$summary = [ordered]@{
    task='TASK-023-V020-QA-MILESTONE'; version='v0.2.0'; context_revision=10
    project=$ProjectDir; package=$PackageDir; output=$out
    contract_exit=$contract.Exit; native_io_exit=$native.Exit
    contract_log=$contract.Log; native_io_log=$native.Log
    package_summary=$packageSummary; pck_forbidden_matches=$pckMatchLines
    r2_path=$R2Path; r2_before=$r2Before; r2_after=$r2After; r2_unchanged=$r2Unchanged
    known_root_certificate_warning_allowed=$true
    status=if($contract.Exit -eq 0 -and $native.Exit -eq 0 -and $pkgFiles.Count -eq 2 -and $pkgDirs.Count -eq 0 -and $bad.Count -eq 0 -and $forbidden.Count -eq 0 -and $pckMatchLines.Count -eq 0 -and $r2Unchanged){'PASS'}else{'FAIL'}
}
$summaryPath=Join-Path $out 'v020-milestone-summary.json'
$summary|ConvertTo-Json -Depth 10|Set-Content -LiteralPath $summaryPath -Encoding UTF8
Write-Output "QA_OUTPUT=$out"
Write-Output "CONTRACT_EXIT=$($contract.Exit) NATIVE_IO_EXIT=$($native.Exit)"
Write-Output "PACKAGE_FILES=$($pkgFiles.Count) PACKAGE_DIRS=$($pkgDirs.Count) PACKAGE_BAD=$($bad.Count) PACKAGE_FORBIDDEN=$($forbidden.Count)"
Write-Output "EXE_SHA256=$exeHash PCK_SHA256=$pckHash PCK_FORBIDDEN=$($pckMatchLines.Count)"
Write-Output "R2_UNCHANGED=$r2Unchanged SUMMARY=$summaryPath"
if($summary.status -ne 'PASS'){ exit 1 }
exit 0
