# r6-twins.ps1 - for each known "twin family", compare the shipped models byte-by-byte with
# name fields masked, and report whether the GEOMETRY is identical.
# Mask = zero out the ASCII runs that are 2..32 chars and appear in a name position, plus the
# 0x1F/0x704/0x101 name regions. Simplest robust approach: replace every printable ASCII run with
# a single marker, then hash. Geometry floats are binary, so they survive untouched.
param([string]$W3D = 'mod\uk\Art\W3D')
$ErrorActionPreference='Stop'

function Get-GeomKey([string]$path) {
  $b = [IO.File]::ReadAllBytes($path)
  $out = New-Object System.Collections.Generic.List[byte]
  $i = 0
  while ($i -lt $b.Length) {
    $c = $b[$i]
    # a run of >=2 printable chars terminated by a NUL is a name string
    if ($c -ge 32 -and $c -lt 127) {
      $j = $i
      while ($j -lt $b.Length -and $b[$j] -ge 32 -and $b[$j] -lt 127) { $j++ }
      $runLen = $j - $i
      $nul = ($j -lt $b.Length -and $b[$j] -eq 0)
      if ($runLen -ge 2 -and $nul) {
        $out.Add(0x01)   # single marker byte for the whole name
        $i = $j + 1
        continue
      }
      # short / unterminated printable run: keep verbatim
      for ($k = $i; $k -lt $j; $k++) { $out.Add($b[$k]) }
      $i = $j
      continue
    }
    $out.Add($c)
    $i++
  }
  $arr = $out.ToArray()
  $sha = [System.Security.Cryptography.SHA256]::Create()
  return ($sha.ComputeHash($arr) | ForEach-Object { $_.ToString('x2') }) -join ''
}

$families = @(
  @{ name = 'T64 (UKRL1TANK) / T72 (UKRL2TANK)'; a = 'UKRL1TANK.w3d'; b = 'UKRL2TANK.w3d' },
  @{ name = 'Strilets (UKRI1REBEL) / Volunteer (UKRI2VOL)'; a = 'UKRI1REBEL.w3d'; b = 'UKRI2VOL.w3d' },
  @{ name = 'Diversant (UKRI6SAB) / Sokol (UKRC1SOKOL)'; a = 'UKRI6SAB.w3d'; b = 'UKRC1SOKOL.w3d' },
  @{ name = 'FPV (UKRZ1SCOUT) / Bober (UKRC4SCOUT)'; a = 'UKRZ1SCOUT.w3d'; b = 'UKRC4SCOUT.w3d' },
  @{ name = 'Abrams (UKRE1LEO) / Trophy (UKRM1MAR)'; a = 'UKRE1LEO.w3d'; b = 'UKRM1MAR.w3d' }
)

Write-Host "FAMILY`tA_BYTES`tB_BYTES`tA_GEOMKEY`tB_GEOMKEY`tSAME_GEOM"
foreach ($f in $families) {
  $pa = Join-Path $W3D $f.a
  $pb = Join-Path $W3D $f.b
  if (-not (Test-Path $pa) -or -not (Test-Path $pb)) { Write-Host ($f.name + "`tMISSING"); continue }
  $ka = Get-GeomKey $pa
  $kb = Get-GeomKey $pb
  $la = (Get-Item $pa).Length
  $lb = (Get-Item $pb).Length
  $same = if ($ka -eq $kb) { 'YES' } else { 'no' }
  Write-Host ("{0}`t{1}`t{2}`t{3}`t{4}`t{5}" -f $f.name, $la, $lb, $ka.Substring(0,16), $kb.Substring(0,16), $same)
}
