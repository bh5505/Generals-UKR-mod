# AD-DupCensus.ps1 - art-director census of duplicate MappedImage cells.
# For every cell in a duplicate group: sheet, size, colours, hash, and every INI that
# references the name (so "visible" is evidence, not an assumption).
# Pure ASCII. Read-only.
param(
  [string]$IniPath = 'mod\uk\Data\INI\MappedImages\HandCreated\UkraineMappedImages.INI',
  [string]$OutCsv  = 'mod\work\review-ring\AD-dup-census.csv'
)
$ErrorActionPreference = 'Stop'
$root = Split-Path $PSScriptRoot -Parent
$texDir = Join-Path $root 'mod\uk\Art\Textures'
$iniDir = Join-Path $root 'mod\uk\Data\INI'
$hcFull = Join-Path $root $IniPath

# ---- parse cells
$lines = [System.IO.File]::ReadAllLines($hcFull, [System.Text.Encoding]::UTF8)
$imgs = @(); $cur = $null
for ($i=0; $i -lt $lines.Count; $i++) {
  $L = $lines[$i]
  if ($L -match '^\s*MappedImage\s+(\S+)') { $cur = @{Name=$Matches[1];Tex='';L=0;T=0;R=0;B=0}; continue }
  if ($cur) {
    if ($L -match '^\s*Texture\s*=\s*(\S+)') { $cur.Tex = $Matches[1] }
    if ($L -match '^\s*Coords\s*=\s*Left:(-?\d+)\s+Top:(-?\d+)\s+Right:(-?\d+)\s+Bottom:(-?\d+)') {
      $cur.L=[int]$Matches[1]; $cur.T=[int]$Matches[2]; $cur.R=[int]$Matches[3]; $cur.B=[int]$Matches[4]
    }
    if ($L -match '^\s*End\s*$') { $imgs += [pscustomobject]$cur; $cur = $null }
  }
}

# ---- reference index: name -> list of files that mention it (excluding its own definition file)
$files = @(Get-ChildItem $iniDir -Recurse -Filter '*.ini')
$texts = @{}
foreach ($f in $files) {
  if ($f.FullName -eq $hcFull) { continue }
  $texts[$f] = [System.IO.File]::ReadAllText($f.FullName)
}
function Get-RefFiles([string]$n) {
  $hits = @()
  foreach ($f in $texts.Keys) {
    if ($texts[$f].IndexOf($n, [StringComparison]::OrdinalIgnoreCase) -ge 0) { $hits += $f.Name }
  }
  return $hits
}

# ---- hashes
$cache = @{}
function Get-CellInfo($im) {
  $cw = $im.R - $im.L; $ch = $im.B - $im.T
  if ($cw -le 0 -or $ch -le 0) { return $null }
  if ($im.Tex -notmatch '\.tga$') { return $null }
  if (-not $cache.ContainsKey($im.Tex)) {
    $p = Join-Path $texDir $im.Tex
    if (-not (Test-Path $p)) { return $null }
    $bb = [System.IO.File]::ReadAllBytes($p)
    $cache[$im.Tex] = @{
      B=$bb
      W=[int]$bb[12]+([int]$bb[13] -shl 8)
      H=[int]$bb[14]+([int]$bb[15] -shl 8)
      D=[int]($bb[16]/8)
      T=[bool]($bb[17] -band 0x20)
      O=18
    }
  }
  $s = $cache[$im.Tex]
  if ($im.R -gt $s.W -or $im.B -gt $s.H) { return $null }
  $buf = New-Object System.Collections.Generic.List[byte]
  $set = New-Object 'System.Collections.Generic.HashSet[int]'
  for ($y=0; $y -lt $ch; $y++) {
    $sy = if ($s.T) { $im.T+$y } else { $s.H-1-($im.T+$y) }
    for ($x=0; $x -lt $cw; $x++) {
      $o = $s.O + (($sy*$s.W) + ($im.L+$x))*$s.D
      if ($o+2 -ge $s.B.Length) { continue }
      $buf.Add($s.B[$o]); $buf.Add($s.B[$o+1]); $buf.Add($s.B[$o+2])
      $k = ([int]$s.B[$o+2] -shl 16) -bor ([int]$s.B[$o+1] -shl 8) -bor [int]$s.B[$o]
      [void]$set.Add($k)
    }
  }
  $arr = $buf.ToArray()
  $md5 = [System.BitConverter]::ToString(
    [System.Security.Cryptography.MD5]::Create().ComputeHash($arr)).Replace('-','')
  return [pscustomobject]@{ Hash=$md5; Colours=$set.Count; W=$cw; H=$ch }
}

$all = @()
foreach ($im in $imgs) {
  $info = Get-CellInfo $im
  if (-not $info) { continue }
  $refs = @(Get-RefFiles $im.Name)
  $all += [pscustomobject]@{
    Name=$im.Name; Tex=$im.Tex; W=$info.W; H=$info.H
    Colours=$info.Colours; Hash=$info.Hash
    RefCount=$refs.Count
    RefFiles=($refs -join ';')
    Vis=if ($refs.Count -gt 0) { 'VISIBLE' } else { 'ORPHAN' }
  }
}

$dupes = @($all | Group-Object Hash | Where-Object { $_.Count -gt 1 } | Sort-Object Count -Descending)
'' | Out-File -FilePath (Join-Path $root $OutCsv) -Encoding ASCII
$rows = @()
$gi = 0
foreach ($g in $dupes) {
  $gi++
  foreach ($c in $g.Group) {
    $rows += [pscustomobject]@{
      Group=$gi; Count=$g.Count; Name=$c.Name; Sheet=$c.Tex; Size=("{0}x{1}" -f $c.W,$c.H)
      Colours=$c.Colours; Visibility=$c.Vis; RefCount=$c.RefCount; RefFiles=$c.RefFiles; Hash=$c.Hash
    }
  }
}
$rows | Export-Csv -Path (Join-Path $root $OutCsv) -NoTypeInformation -Encoding ASCII

$visCells = @($rows | Where-Object { $_.Visibility -eq 'VISIBLE' }).Count
$orphCells = @($rows | Where-Object { $_.Visibility -eq 'ORPHAN' }).Count
$visGroups = @($dupes | Where-Object { @($_.Group | Where-Object { (Get-RefFiles $_.Name).Count -gt 0 }).Count -gt 0 }).Count

'=== AD dup census ==='
'   cells total (hashed)     : {0}' -f $all.Count
'   duplicate groups         : {0}' -f $dupes.Count
'   duplicate cells          : {0}' -f $rows.Count
'   ... with >=1 live ref    : {0}' -f $visCells
'   ... orphaned (no refs)   : {0}' -f $orphCells
'   groups touching a live cell: {0}' -f $visGroups
''
foreach ($r in $rows) {
  '{0,-3} {1,-30} {2,-7} {3,-4} cfg={4,-4} {5,-7} refs={6} [{7}]' -f `
    $r.Group, $r.Name, $r.Sheet, $r.Size, $r.Colours, $r.Visibility, $r.RefCount, $r.RefFiles
}
''
'CSV: {0}' -f $OutCsv
