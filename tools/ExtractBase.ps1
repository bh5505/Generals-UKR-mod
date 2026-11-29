# ExtractBase.ps1 - extract the base-game .w3d files an object needs, from every archive that
# ships them (base Generals W3D.big + W3DZH.big), into mod\work\baseart\Art\W3D\.
# The base game is a two-archive install: Zero Hour loads Generals' W3D.big as well, so
# UBPalace/UBSupply/UBBarracks_A4* live in the OLDER archive, not W3DZH.
param(
  [Parameter(Mandatory=$true)][string[]]$Models,
  [string]$OutDir = 'C:\Users\libby\Default Project\mod\work\baseart'
)
$ErrorActionPreference = 'Stop'
# CLI array args collapse into one comma-joined string on this shell - normalise.
$Models = @($Models | ForEach-Object { $_ -split ',' } | ForEach-Object { $_.Trim() } | Where-Object { $_ })
$archives = @(
  'C:\Program Files\EA Games\Command and Conquer Generals Zero Hour\Command and Conquer Generals\W3D.big',
  'C:\Program Files\EA Games\Command and Conquer Generals Zero Hour\Command and Conquer Generals Zero Hour\W3DZH.big'
)
$work = 'C:\Users\libby\Default Project\mod\work'
$indexes = @(
  (Join-Path $work 'index-w3d-gen.txt'),
  (Join-Path $work 'index-w3dzh.txt')
)
New-Item -ItemType Directory -Force (Join-Path $OutDir 'Art\W3D') | Out-Null

foreach ($m in $Models) {
  $want = $m.ToLower()
  $done = $false
  for ($i = 0; $i -lt $indexes.Count; $i++) {
    $idx = $indexes[$i]
    if (-not (Test-Path $idx)) { continue }
    $hit = $null
    foreach ($line in [System.IO.File]::ReadLines($idx)) {
      $parts = $line -split "`t"
      if ($parts.Count -lt 3) { continue }
      $leaf = ($parts[0] -replace '^.*[\\/]', '')
      if (($leaf -replace '\.w3d$', '').ToLower() -eq $want) { $hit = $parts; break }
    }
    if (-not $hit) { continue }
    $off = [long]$hit[1]; $size = [int]$hit[2]
    $dest = Join-Path (Join-Path $OutDir 'Art\W3D') ((Split-Path $hit[0] -Leaf))
    $fs = [System.IO.File]::OpenRead($archives[$i])
    $fs.Position = $off
    $buf = New-Object byte[] $size
    $read = 0
    while ($read -lt $size) {
      $n = $fs.Read($buf, $read, $size - $read)
      if ($n -le 0) { break }
      $read += $n
    }
    $fs.Close()
    [System.IO.File]::WriteAllBytes($dest, $buf)
    '{0,-24} <- {1} ({2} bytes)' -f $m, (Split-Path $archives[$i] -Leaf), $size
    $done = $true
    break
  }
  if (-not $done) { '{0,-24} *** NOT FOUND in either archive ***' -f $m }
}
