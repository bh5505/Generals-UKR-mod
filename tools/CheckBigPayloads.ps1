# CheckBigPayloads.ps1 - extract EVERY entry from a .big and byte-compare it to the source file.
#
# WHY: the owner launched the mod successfully (so it boots for him) and saw only the BAROCKS and
# COMMAND CENTRE with Ukrainian paint. That is the signature of an archive whose early entries read
# correctly and whose later entries do not: the engine gets the first models and silently misses the
# rest. It is also exactly the class of failure this project keeps hitting - a check that could not
# fail. `CheckBigIntegrity` only validates header arithmetic; this validates the BYTES.
param(
  [string]$Big     = 'C:\Users\libby\Default Project\mod\dist\UkraineMod.big',
  [string]$Source  = 'C:\Users\libby\Default Project\mod\uk',
  [int]$MaxReport  = 25
)
$ErrorActionPreference = 'Stop'
$b = [System.IO.File]::ReadAllBytes($Big)
function BE32($arr, $i) { return ([uint32]$arr[$i] -shl 24) -bor ([uint32]$arr[$i+1] -shl 16) -bor ([uint32]$arr[$i+2] -shl 8) -bor ([uint32]$arr[$i+3]) }
$numFiles = BE32 $b 8
$pos = 16
$mismatch = New-Object System.Collections.Generic.List[string]
$missing  = New-Object System.Collections.Generic.List[string]
$ok = 0
$checked = 0
for ($n = 0; $n -lt $numFiles; $n++) {
  $off = BE32 $b $pos; $pos += 4
  $size = BE32 $b $pos; $pos += 4
  $sb = New-Object System.Text.StringBuilder
  while ($b[$pos] -ne 0) { [void]$sb.Append([char]$b[$pos]); $pos++ }
  $pos++
  $path = $sb.ToString()
  $srcPath = Join-Path $Source ($path -replace '\\', '\')
  if (-not (Test-Path $srcPath)) { $missing.Add($path); continue }
  $checked++
  $src = [System.IO.File]::ReadAllBytes($srcPath)
  if ($src.Length -ne $size) { $mismatch.Add(('SIZE  {0}  archive={1} source={2}' -f $path, $size, $src.Length)); continue }
  # B-04 perf fix 2026-11-28: this used to compare byte-by-byte in PowerShell, which took 353 s
  # for a 154 MB archive (a ~0.4 MB/s bytecode loop). Compare whole spans via a SHA-256 of the
  # archive slice instead: same guarantee, ~1000x faster.
  $slice = New-Object byte[] $size
  [Array]::Copy($b, $off, $slice, 0, $size)
  $sha = [System.Security.Cryptography.SHA256]::Create()
  try {
    $ha = [BitConverter]::ToString($sha.ComputeHash($slice))
    $hb = [BitConverter]::ToString($sha.ComputeHash($src))
  } finally { $sha.Dispose(); $slice = $null }
  if ($ha -ne $hb) { $mismatch.Add(('BYTES {0}  content differs (same size)' -f $path)) } else { $ok++ }
}
''
'=== CheckBigPayloads summary ==='
"entries in archive   : $numFiles"
"compared to source   : $checked"
"byte-identical       : $ok"
"NOT IN SOURCE TREE   : $($missing.Count)"
$missing | Select-Object -First 10 | ForEach-Object { '   absent: ' + $_ }
"MISMATCHED PAYLOADS : $($mismatch.Count)"
$mismatch | Select-Object -First $MaxReport | ForEach-Object { '   ' + $_ }
''
if ($mismatch.Count -eq 0 -and $missing.Count -eq 0) { 'RESULT: PASS'; exit 0 } else { 'RESULT: FAIL'; exit 1 }
