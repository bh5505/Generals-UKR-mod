# EGInventory.ps1 - compact per-file inventory: headers, sub-objects, meshes, textures
param([Parameter(Mandatory=$true)][string]$Dir)
$ErrorActionPreference = 'Stop'
function U32([byte[]]$d, [int]$o) { return ([int]$d[$o]) -bor ([int]$d[$o+1] -shl 8) -bor ([int]$d[$o+2] -shl 16) -bor ([int]$d[$o+3] -shl 24) }
function StrAt([byte[]]$d, [int]$o, [int]$n) { $e = $o; while ($e -lt ($o + $n) -and $d[$e] -ne 0) { $e++ }; [System.Text.Encoding]::ASCII.GetString($d, $o, $e - $o) }
$files = Get-ChildItem $Dir -Filter 'UBBarrksEG*.W3D' | Sort-Object Name
foreach ($f in $files) {
  $b = [System.IO.File]::ReadAllBytes($f.FullName)
  $hier = ''; $anim = ''; $cpa = ''; $hlod = ''; $hm = ''
  $subs = New-Object System.Collections.Generic.List[string]
  $meshes = New-Object System.Collections.Generic.List[string]
  $tess = New-Object System.Collections.Generic.List[string]
  function AddU([System.Collections.Generic.List[string]]$l, [string]$s) {
    $su = $s.ToUpper()
    foreach ($x in $l) { if ($x.ToUpper() -eq $su) { return } }
    $l.Add($s)
  }
  function Walk([int]$start, [int]$end) {
    $p = $start
    while ($p + 8 -le $end) {
      $cid = U32 $b $p
      $raw = U32 $b ($p + 4)
      $size = $raw -band 0x7FFFFFFF
      $data = $p + 8
      if ($size -le 0) { break }
      if (($data + $size) -gt $end) { break }
      if ($cid -eq 0x101 -and $size -ge 24) { $script:hier = (StrAt $b ($data + 4) 16) }
      elseif ($cid -eq 0x201 -and $size -ge 36) { $script:anim = (StrAt $b ($data + 4) 16) + '.' + (StrAt $b ($data + 20) 16) }
      elseif ($cid -eq 0x281 -and $size -ge 36) { $script:cpa = (StrAt $b ($data + 4) 16) + '.' + (StrAt $b ($data + 20) 16) }
      elseif ($cid -eq 0x701 -and $size -ge 36) { $script:hlod = (StrAt $b ($data + 8) 16) + '.' + (StrAt $b ($data + 24) 16) }
      elseif ($cid -eq 0x301 -and $size -ge 32) { $script:hm = (StrAt $b ($data + 4) 16) + '.' + (StrAt $b ($data + 20) 16) }
      elseif ($cid -eq 0x704 -and $size -ge 36) { AddU $subs ((StrAt $b ($data + 4) 32)) }
      elseif ($cid -eq 0x1F -and $size -ge 108) { AddU $meshes ((StrAt $b ($data + 8) 16)) }
      elseif ($cid -eq 0x32 -and $size -ge 4) { $cap = $size; if ($cap -gt 64) { $cap = 64 }; AddU $tess ((StrAt $b $data $cap)) }
      elseif ($raw -band 0x80000000) { Walk $data ($data + $size) }
      $p = $data + $size
    }
  }
  Walk 0 $b.Length
  '##### ' + $f.Name + ' (' + $b.Length + ' B)'
  '  HIER=[' + $hier + ']  HLOD=' + $hlod
  '  ANIM=' + $anim
  if ($cpa.Length -gt 0) { '  CPANIM=' + $cpa }
  if ($hm.Length -gt 0) { '  HMODEL=' + $hm }
  '  SUB(' + $subs.Count + '): ' + ($subs -join ' | ')
  '  MESH(' + $meshes.Count + '): ' + ($meshes -join ' | ')
  '  TEX(' + $tess.Count + '): ' + ($tess -join ' | ')
}
