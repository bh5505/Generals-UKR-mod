# W3DAuditAll.ps1 - run W3DValidate.ps1 -Strict over every .w3d in a directory, in parallel.
# Prints only the failures with their first problem line, plus a summary. Exit 1 if any fail.
param(
  [string]$W3DDir = 'C:\Users\libby\Default Project\mod\uk\Art\W3D',
  [int]$Throttle = 8,
  [string]$OutFile
)
$ErrorActionPreference = 'Stop'
$w = 'C:\Users\libby\Default Project'
$val = Join-Path $w 'tools\W3DValidate.ps1'
$files = Get-ChildItem $W3DDir -Filter '*.w3d' | Sort-Object Name

$iss = [initialsessionstate]::CreateDefault()
$pool = [runspacefactory]::CreateRunspacePool(1, $Throttle, $iss, $Host)
$pool.Open()
$jobs = @()
foreach ($f in $files) {
  $ps = [powershell]::Create()
  $ps.RunspacePool = $pool
  [void]$ps.AddScript({
    param($val, $p)
    $o = & powershell -NoProfile -ExecutionPolicy Bypass -File $val -Path $p -Strict -Quiet 2>&1
    $code = $LASTEXITCODE
    $first = ($o | Where-Object { $_ -match '^\s*X ' } | Select-Object -First 1)
    [pscustomobject]@{ File = (Split-Path $p -Leaf); Pass = ($code -eq 0); Detail = "$first" }
  }).AddArgument($val).AddArgument($f.FullName)
  $jobs += [pscustomobject]@{ PS = $ps; Handle = $ps.BeginInvoke(); Name = $f.Name }
}
$rows = @()
foreach ($j in $jobs) {
  $r = $j.PS.EndInvoke($j.Handle)
  if ($r) { $rows += $r } else { $rows += [pscustomobject]@{ File=$j.Name; Pass=$false; Detail='no output' } }
  $j.PS.Dispose()
}
$pool.Close()

$fail = @($rows | Where-Object { -not $_.Pass })
$pass = @($rows | Where-Object { $_.Pass })
"$($rows.Count) models checked : PASS=$($pass.Count)  FAIL=$($fail.Count)"
if ($fail.Count -gt 0) {
  ''
  'FAILURES:'
  foreach ($f in $fail) { "{0,-34} {1}" -f $f.File, $f.Detail }
}
if ($OutFile) {
  $rows | Sort-Object File | ForEach-Object { "{0}`t{1}`t{2}" -f $_.File, $(if($_.Pass){'PASS'}else{'FAIL'}), $_.Detail } |
    Set-Content -Path $OutFile -Encoding UTF8
  "written: $OutFile"
}
if ($fail.Count -gt 0) { exit 1 }
exit 0
