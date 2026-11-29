# W3DAuditAll2.ps1 - like W3DAuditAll but captures ALL problem lines (runs non-Quiet).
param(
  [string]$W3DDir = 'C:\Users\libby\Default Project\mod\uk\Art\W3D',
  [int]$Throttle = 8,
  [string]$OutFile,
  [string]$Only
)
$ErrorActionPreference = 'Stop'
$w = 'C:\Users\libby\Default Project'
$val = Join-Path $w 'tools\W3DValidate.ps1'
$files = Get-ChildItem $W3DDir -Filter '*.w3d' | Sort-Object Name
if ($Only) { $sel = Get-Content $Only; $files = $files | Where-Object { $sel -contains $_.Name } }

$iss = [initialsessionstate]::CreateDefault()
$pool = [runspacefactory]::CreateRunspacePool(1, $Throttle, $iss, $Host)
$pool.Open()
$jobs = @()
foreach ($f in $files) {
  $ps = [powershell]::Create()
  $ps.RunspacePool = $pool
  [void]$ps.AddScript({
    param($val, $p)
    $o = & powershell -NoProfile -ExecutionPolicy Bypass -File $val -Path $p 2>&1
    $probs = @($o | Where-Object { $_ -match '^\s+X ' } | ForEach-Object { ($_ -replace '^\s+X ', '').Trim() })
    [pscustomobject]@{ File = (Split-Path $p -Leaf); N = $probs.Count; Probs = $probs }
  }).AddArgument($val).AddArgument($f.FullName)
  $jobs += [pscustomobject]@{ PS = $ps; Handle = $ps.BeginInvoke(); Name = $f.Name }
}
$rows = @()
foreach ($j in $jobs) { $r = $j.PS.EndInvoke($j.Handle); if ($r) { $rows += $r }; $j.PS.Dispose() }
$pool.Close()

# classify
$classes = @{}
foreach ($r in $rows) {
  foreach ($p in $r.Probs) {
    $k = $p
    if ($p -match 'refers to a mesh that does not exist') { $k = 'PHANTOM-SUBOBJECT (mesh missing)' }
    elseif ($p -match 'prefix does not match any HLOD') { $k = 'SUB-PREFIX-NO-HLOD' }
    elseif ($p -match 'is not dotted') { $k = 'SUB-NOT-DOTTED' }
    elseif ($p -match 'references no texture') { $k = 'NO-TEXTURE (grey, cosmetic)' }
    elseif ($p -match 'is not referenced by any HLOD') { $k = 'MESH-UNREFERENCED' }
    elseif ($p -match 'references hierarchy .* another file') { $k = 'HLOD-FOREIGN-HIERARCHY' }
    elseif ($p -match 'has empty container name') { $k = 'EMPTY-CONTAINER' }
    $classes[$k] = 1 + [int]$classes[$k]
  }
}
"models=$($rows.Count)"
'--- problem classes ---'
$classes.GetEnumerator() | Sort-Object Value -Descending | ForEach-Object { "{0,6}  {1}" -f $_.Value, $_.Key }
if ($OutFile) {
  $lines = @()
  foreach ($r in ($rows | Sort-Object File)) {
    foreach ($p in $r.Probs) { $lines += ("{0}`t{1}" -f $r.File, $p) }
  }
  $lines | Set-Content -Path $OutFile -Encoding UTF8
  "written: $OutFile"
}
