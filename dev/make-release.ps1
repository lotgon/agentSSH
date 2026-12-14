# Builds the release files of a tag: claude-ssh.zip and SHA256SUMS.
#   powershell -NoProfile -ExecutionPolicy Bypass -File dev\make-release.ps1 -Tag v0.3.0 -OutDir C:\tmp\rel
# SHA256SUMS lists the zip and every file in it (sha256sum -c format) and, in a comment line,
# the tool hash that the window prints ("tool <version> sha256 <hash>").
# Not part of the release zip (export-ignore). Keep this file ASCII-only.
param([Parameter(Mandatory)][string]$Tag, [Parameter(Mandatory)][string]$OutDir)
$ErrorActionPreference = 'Stop'
$repo = Split-Path -Parent $PSScriptRoot
$OutDir = [IO.Path]::GetFullPath($OutDir)
if (Test-Path $OutDir) { Remove-Item $OutDir -Recurse -Force }
New-Item -ItemType Directory -Path $OutDir | Out-Null
$zip = Join-Path $OutDir 'claude-ssh.zip'
& git -C $repo archive --format=zip --prefix=claude-ssh/ -o $zip $Tag
if ($LASTEXITCODE -ne 0) { throw "git archive failed for $Tag" }

$x = Join-Path $OutDir 'x'
Expand-Archive -Path $zip -DestinationPath $x
$tool = Join-Path $x 'claude-ssh'
$line = (& powershell.exe -NoProfile -ExecutionPolicy Bypass -File (Join-Path $tool 'claude-ssh.ps1') -ToolHash | Out-String).Trim()
if ($line -notmatch '^(\S+) ([0-9a-f]{64})$') { throw "unexpected -ToolHash output: $line" }
$ver = $Matches[1]; $toolSum = $Matches[2]
if ("v$ver" -ne $Tag) { throw "VERSION says $ver, the tag is $Tag" }

function Get-Sha256 { param([string]$Path) (Get-FileHash -LiteralPath $Path -Algorithm SHA256).Hash.ToLower() }
$names = [string[]]@(Get-ChildItem -LiteralPath $x -Recurse -File -Force | ForEach-Object { $_.FullName.Substring($x.Length + 1).Replace('\', '/') })
[Array]::Sort($names, [StringComparer]::Ordinal)
$sb = New-Object Text.StringBuilder
[void]$sb.Append("# Claude SSH $Tag`n")
[void]$sb.Append("# tool $ver sha256 $toolSum`n")
[void]$sb.Append(('{0}  claude-ssh.zip' -f (Get-Sha256 $zip))).Append("`n")
foreach ($n in $names) { [void]$sb.Append(('{0}  {1}' -f (Get-Sha256 (Join-Path $x $n)), $n)).Append("`n") }
[IO.File]::WriteAllText((Join-Path $OutDir 'SHA256SUMS'), $sb.ToString(), (New-Object Text.UTF8Encoding($false)))
Remove-Item $x -Recurse -Force
"zip:        $zip"
"SHA256SUMS: $(Join-Path $OutDir 'SHA256SUMS') ($($names.Count) files)"
"tool $ver sha256 $toolSum"
