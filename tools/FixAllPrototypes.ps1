# FixAllPrototypes.ps1 - repair 0x740 collision-box prototype names and 0x704 sub-object names so
# their PREFIX is always the model's own name. Leaves are left untouched (re-tagging leaves would
# double-prefix names like "UKRA1ARM_A4.P25PMCONSUP05").
#
# Why: a 0x740 box prototype registers globally by name, exactly like a mesh. Converted construction
# models kept the BASE donor name ("UBARMDEAL_A4.BOX05"), which is both a first-wins bleed point and a
# reason the engine would on-demand load base GLA art. A 0x704 sub-object whose prefix is not the model
# name also fails resolution, making the model render as nothing.
param(
  [string]$ShipDir = 'C:\Users\libby\Default Project\mod\uk\Art\W3D',
  [switch]$DryRun
)
$ErrorActionPreference = 'Stop'

function U32([byte[]]$d, [int]$o) { return ([int]$d[$o]) -bor ([int]$d[$o+1] -shl 8) -bor ([int]$d[$o+2] -shl 16) -bor ([int]$d[$o+3] -shl 24) }
function Str([byte[]]$d, [int]$o, [int]$n) { $e = $o; while ($e -lt ($o + $n) -and $d[$e] -ne 0) { $e++ }; [System.Text.Encoding]::ASCII.GetString($d, $o, $e - $o) }
function WriteStr([byte[]]$d, [int]$o, [int]$cap, [string]$s) {
  for ($k = 0; $k -lt $cap; $k++) { $d[$o + $k] = 0 }
  $bytes = [System.Text.Encoding]::ASCII.GetBytes($s)
  [Array]::Copy($bytes, 0, $d, $o, $bytes.Length)
}

$fixedFiles = 0
foreach ($f in (Get-ChildItem $ShipDir -Filter 'UKR*.w3d' | Sort-Object Name)) {
  $b = [System.IO.File]::ReadAllBytes($f.FullName)
  $hlod = $null
  $nameOffs = New-Object System.Collections.Generic.List[int]   # payload offsets of 0x740/0x704 names
  $caps = New-Object System.Collections.Generic.List[int]

  # recursive walk (this pattern is proven in CheckSubObjects.ps1)
  function Walk([int]$s, [int]$e) {
    $p = $s
    while ($p + 8 -le $e) {
      $cid = U32 $b $p
      $raw = U32 $b ($p + 4)
      $size = $raw -band 0x7FFFFFFF
      $data = $p + 8
      if ($size -le 0) { break }
      if (($data + $size) -gt $e) { break }
      if ($cid -eq 0x701 -and $size -ge 40) {
        if (-not $script:HlodName) { $script:HlodName = (Str $b ($data + 8) 16) }
      } elseif ($cid -eq 0x740 -and $size -ge 40) {
        $script:Offs.Add($data + 8); $script:Cap.Add(32)
      } elseif ($cid -eq 0x704 -and $size -ge 36) {
        $script:Offs.Add($data + 4); $script:Cap.Add(32)
      } elseif ($raw -band 0x80000000) { Walk $data ($data + $size) }
      $p = $data + $size
    }
  }
  $script:HlodName = $null
  $script:Offs = New-Object System.Collections.Generic.List[int]
  $script:Cap = New-Object System.Collections.Generic.List[int]
  Walk 0 $b.Length
  $hlod = $script:HlodName
  $nameOffs = $script:Offs

  if (-not $hlod) { continue }
  $modelUpper = $hlod.ToUpper()
  $changed = 0

  for ($i = 0; $i -lt $nameOffs.Count; $i++) {
    $off = $nameOffs[$i]
    $cur = Str $b $off 32
    $dot = $cur.IndexOf('.')
    $leaf = if ($dot -ge 0) { $cur.Substring($dot + 1) } else { $cur }
    if (-not $leaf) { continue }
    $new = $modelUpper + '.' + $leaf
    if ($new -ne $cur) {
      if ($new.Length -gt 31) {
        '  ! too long, skipped in {0}: {1}' -f $f.Name, $new
        continue
      }
      if (-not $DryRun) { WriteStr $b $off 32 $new }
      $changed++
    }
  }

  if ($changed -gt 0) {
    if (-not $DryRun) { [System.IO.File]::WriteAllBytes($f.FullName, $b) }
    $fixedFiles++
    '{0,-24} model={1,-20} names rewritten={2}' -f $f.Name, $hlod, $changed
  }
}
"files changed: $fixedFiles"
