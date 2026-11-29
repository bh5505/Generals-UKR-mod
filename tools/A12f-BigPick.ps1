# A12f-BigPick.ps1 - extract named entries from a .big by exact path.
# Written because BigExtract.ps1 -Only uses -like on "*substr*" and silently extracted 0 of 1235
# entries against the deployed archive (paths are stored with backslashes, the filter was fine, but
# the call was made with an array that bound oddly). This is exact-match and reports every miss.
param(
  [Parameter(Mandatory=$true)][string]$BigPath,
  [Parameter(Mandatory=$true)][string]$OutDir,
  [Parameter(Mandatory=$true)][string]$Paths,       # exact archive paths, backslash separated, ';'-delimited
  [switch]$List                                      # just print matching archive names
)
$ErrorActionPreference = 'Stop'
function BE32($b) {
  $x = [uint32]$b[0]; $y = [uint32]$b[1]; $z = [uint32]$b[2]; $w = [uint32]$b[3]
  [uint32](($x -shl 24) -bor (($y -shl 16) -band 0xFFFFFF) -bor (($z -shl 8) -band 0xFFFF) -bor ($w -band 0xFF))
}
$fs = [System.IO.File]::OpenRead($BigPath)
$br = New-Object System.IO.BinaryReader($fs)
try {
  $magic = [System.Text.Encoding]::ASCII.GetString($br.ReadBytes(4))
  if ($magic -ne 'BIGF') { throw "not a BIG archive: $BigPath" }
  [void]$br.ReadUInt32()
  $n = BE32 $br.ReadBytes(4)
  [void](BE32 $br.ReadBytes(4))
  $ents = New-Object System.Collections.Generic.List[object]
  for ($i = 0; $i -lt $n; $i++) {
    $off = BE32 $br.ReadBytes(4)
    $sz  = BE32 $br.ReadBytes(4)
    $bytes = New-Object System.Collections.Generic.List[byte]
    do { $c = $br.ReadByte(); if ($c -ne 0) { [void]$bytes.Add($c) } } while ($c -ne 0)
    $ents.Add([pscustomobject]@{ Off = [int64]$off; Size = [int]$sz; Path = [System.Text.Encoding]::ASCII.GetString($bytes.ToArray()) })
  }
  "archive: {0}  entries={1}" -f (Split-Path $BigPath -Leaf), $ents.Count
  if ($List) {
    foreach ($e in $ents) { $e.Path }
    return
  }
  $wanted = @($Paths -split ';' | Where-Object { $_ -and $_.Trim() } | ForEach-Object { $_.Trim() })
  New-Item -ItemType Directory -Force $OutDir | Out-Null
  foreach ($w in $wanted) {
    $hit = @($ents | Where-Object { $_.Path -eq $w })
    if ($hit.Count -eq 0) {
      $near = @($ents | Where-Object { $_.Path -like ('*' + (Split-Path $w -Leaf) + '*') } | Select-Object -First 3)
      "MISS  {0}   (near: {1})" -f $w, (($near | ForEach-Object { $_.Path }) -join ' | ')
      continue
    }
    $e = $hit[0]
    $dest = Join-Path $OutDir (($e.Path -replace '[\\/]', '_'))
    [void]$fs.Seek($e.Off, 'Begin')
    $data = $br.ReadBytes($e.Size)
    [System.IO.File]::WriteAllBytes($dest, $data)
    $sha = (Get-FileHash $dest -Algorithm SHA256).Hash.Substring(0, 16)
    "HIT   {0}  {1:N0} bytes  sha {2}  -> {3}" -f $e.Path, $e.Size, $sha, (Split-Path $dest -Leaf)
  }
} finally { $fs.Close() }
