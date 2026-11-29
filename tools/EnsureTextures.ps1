# EnsureTextures.ps1 - make sure every texture a converted model references exists in the ship dir.
# For each missing ukr_<name>.tga: locate the base <name> in the game's texture archives, decode it,
# recolour it to the Ukrainian livery, and write a 32-bit TGA. Textures we already ship are skipped,
# so repeated runs only do the delta.
param(
  [Parameter(Mandatory=$true)][string]$Models,          # comma list of .w3d paths, or a directory
  [string]$ShipTex = 'C:\Users\libby\Default Project\mod\uk\Art\Textures',
  [switch]$ReportOnly
)
$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot 'DdsOps.ps1')
$work = 'C:\Users\libby\Default Project\mod\work'

function U32([byte[]]$d, [int]$o) { return ([int]$d[$o]) -bor ([int]$d[$o+1] -shl 8) -bor ([int]$d[$o+2] -shl 16) -bor ([int]$d[$o+3] -shl 24) }
function Str([byte[]]$d, [int]$o, [int]$n) { $e = $o; while ($e -lt ($o + $n) -and $d[$e] -ne 0) { $e++ }; [System.Text.Encoding]::ASCII.GetString($d, $o, $e - $o) }

# ---- texture indexes: name -> (archive, offset, size) ----
$texArchives = @(
  @{ Big = 'C:\Program Files\EA Games\Command and Conquer Generals Zero Hour\Command and Conquer Generals\Textures.big'; Idx = (Join-Path $work 'index-tex-gen.txt') },
  @{ Big = 'C:\Program Files\EA Games\Command and Conquer Generals Zero Hour\Command and Conquer Generals Zero Hour\TexturesZH.big'; Idx = (Join-Path $work 'index-texzh.txt') }
)
foreach ($a in $texArchives) {
  if (-not (Test-Path $a.Idx) -and (Test-Path $a.Big)) {
    powershell -NoProfile -ExecutionPolicy Bypass -File (Join-Path $PSScriptRoot 'BigIndex.ps1') -Big $a.Big -Out $a.Idx 2>&1 | Out-Null
  }
}
$texLoc = @{}
foreach ($a in $texArchives) {
  if (-not (Test-Path $a.Idx)) { continue }
  foreach ($line in [System.IO.File]::ReadLines($a.Idx)) {
    $p = $line -split "`t"
    if ($p.Count -lt 3) { continue }
    $leaf = ($p[0] -replace '^.*[\\/]', '')
    if ($leaf -notmatch '\.(dds|tga)$') { continue }
    $stem = ($leaf -replace '\.[A-Za-z0-9]+$', '').ToLower()
    if (-not $texLoc.ContainsKey($stem)) {
      $texLoc[$stem] = @{ Big = $a.Big; Off = [long]$p[1]; Size = [int]$p[2]; Ext = ($leaf -replace '^.*\.', '') }
    }
  }
}
"texture index entries: $($texLoc.Count)"

# ---- required textures from the models ----
$files = @()
foreach ($m in ($Models -split ',')) {
  $m = $m.Trim()
  if (-not $m) { continue }
  if (Test-Path $m -PathType Container) { $files += (Get-ChildItem $m -Filter '*.w3d').FullName }
  elseif (Test-Path $m) { $files += $m }
}
$required = New-Object System.Collections.Generic.List[string]
foreach ($f in $files) {
  $b = [System.IO.File]::ReadAllBytes($f)
  function WT([int]$s, [int]$e) {
    $p = $s
    while ($p + 8 -le $e) {
      $cid = U32 $b $p
      $raw = U32 $b ($p + 4)
      $size = $raw -band 0x7FFFFFFF
      $data = $p + 8
      if ($size -le 0) { break }
      if (($data + $size) -gt $e) { break }
      if ($cid -eq 0x32 -and $size -ge 4) {
        $cap = [Math]::Min($size, 64)
        $t = (Str $b $data $cap).ToLower()
        if ($t -and $required -notcontains $t) { $required.Add($t) }
      }
      elseif ($raw -band 0x80000000) { WT $data ($data + $size) }
      $p = $data + $size
    }
  }
  WT 0 $b.Length
}

$made = 0; $have = 0; $missing = New-Object System.Collections.Generic.List[string]
foreach ($t in $required) {
  $dest = Join-Path $ShipTex $t
  if (Test-Path $dest) { $have++; continue }
  if ($ReportOnly) { $missing.Add($t); continue }

  $stem = ($t -replace '^ukr_', '') -replace '\.tga$', ''
  if (-not $texLoc.ContainsKey($stem)) { $missing.Add($t); continue }
  $loc = $texLoc[$stem]
  $fs = [System.IO.File]::OpenRead($loc.Big)
  $fs.Position = $loc.Off
  $buf = New-Object byte[] $loc.Size
  $rd = 0
  while ($rd -lt $loc.Size) { $n = $fs.Read($buf, $rd, $loc.Size - $rd); if ($n -le 0) { break }; $rd += $n }
  $fs.Close()
  $tmp = Join-Path $env:TEMP ('ukrtex_' + $stem + '.' + $loc.Ext)
  [System.IO.File]::WriteAllBytes($tmp, $buf)
  try {
    if ($loc.Ext -eq 'dds') { $r = ReadDds $tmp; $w = $r.W; $h = $r.H; $px = $r.Levels[0] }
    else { $r = ReadTga $tmp; $w = $r.W; $h = $r.H; $px = $r.Px }
    $out = RecolorArray $px $w $h
    $null = WriteTga32 $dest $w $h $out
    $made++
    '{0,-30} {1,4}x{2,-4} (from {3})' -f $t, $w, $h, $stem
  } catch {
    $missing.Add($t)
    '  ! could not convert {0}: {1}' -f $t, $_.Exception.Message
  } finally { Remove-Item $tmp -Force -ErrorAction SilentlyContinue }
}
''
"required=$($required.Count)  already shipped=$have  generated=$made  unresolved=$($missing.Count)"
if ($missing.Count -gt 0) {
  'UNRESOLVED (need hand authoring):'
  $missing | Sort-Object | ForEach-Object { '   ' + $_ }
}
