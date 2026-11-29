# FixHierIdentity.ps1 - make every UKR w3d's hierarchy identity equal its own HLOD name.
# Why: HTreeManagerClass::Load_Tree (htreemgr.cpp:113-117) REJECTS a tree whose name
# already exists (case-insensitive). Our CC files declared base GLA's 'UBCMDHQS', which
# the base game owns, so our tree was dropped and our meshes bound to a foreign skeleton
# (renders nothing; anything ANIM-driven asserts: hrawanim.cpp:494 pividx < NumNodes).
# Renaming HIER+ANIM identity to the (already unique) HLOD name also makes the INI's
# existing "Animation = UkrCmdHQ.UkrCmdHQ" resolve, because the anim registers as
# "<hier>.<name>" and lookup is case-insensitive.
param(
  [string]$ShipDir = 'C:\Users\libby\Default Project\mod\uk\Art\W3D',
  [string]$Tools   = 'C:\Users\libby\Default Project\tools',
  [string]$TmpDir  = 'C:\Users\libby\Default Project\mod\work\ukw3d\hierfix'
)
$ErrorActionPreference = 'Stop'
New-Item -ItemType Directory -Force $TmpDir | Out-Null

function U32([byte[]]$d, [int]$o) { return ([int]$d[$o]) -bor ([int]$d[$o+1] -shl 8) -bor ([int]$d[$o+2] -shl 16) -bor ([int]$d[$o+3] -shl 24) }
function Str([byte[]]$d, [int]$o, [int]$n) { $e = $o; while ($e -lt ($o + $n) -and $d[$e] -ne 0) { $e++ }; [System.Text.Encoding]::ASCII.GetString($d, $o, $e - $o) }

# collect hierarchy names + HLOD names per file
function GetIds([byte[]]$b) {
  $hs = New-Object System.Collections.Generic.List[string]
  $hl = New-Object System.Collections.Generic.List[string]
  function W([int]$start, [int]$end) {
    $p = $start
    while ($p + 8 -le $end) {
      $cid = U32 $b $p
      $raw = U32 $b ($p + 4)
      $size = $raw -band 0x7FFFFFFF
      $data = $p + 8
      if ($size -le 0) { break }
      if (($data + $size) -gt $end) { break }
      if ($cid -eq 0x101 -and $size -ge 24) { $script:hs.Add((Str $b ($data + 4) 16)) }
      elseif ($cid -eq 0x701 -and $size -ge 40) { $script:hl.Add((Str $b ($data + 8) 16)) }
      elseif ($raw -band 0x80000000) { W $data ($data + $size) }
      $p = $data + $size
    }
  }
  $script:hs = $hs; $script:hl = $hl
  W 0 $b.Length
  return @{ Hiers = $hs; Hlods = $hl }
}

$patched = 0; $skipped = 0
foreach ($f in (Get-ChildItem $ShipDir -Filter 'UKR*.w3d' | Sort-Object Name)) {
  $b = [System.IO.File]::ReadAllBytes($f.FullName)
  $ids = GetIds $b
  if ($ids.Hlods.Count -ne 1) { throw ($f.Name + ': expected 1 HLOD, got ' + $ids.Hlods.Count) }
  $target = $ids.Hlods[0].ToUpper()
  $needs = $false
  foreach ($h in $ids.Hiers) { if ($h.ToUpper() -ne $target) { $needs = $true } }
  if (-not $needs) { $skipped++; '{0,-22} HIER already {1}' -f $f.Name, $target; continue }

  $tmp = Join-Path $TmpDir ($f.BaseName + '.w3d')
  foreach ($h in ($ids.Hiers | Select-Object -Unique)) {
    powershell -NoProfile -ExecutionPolicy Bypass -File (Join-Path $Tools 'W3DPatch.ps1') `
      -Src $f.FullName -Dst $tmp -OldModel $h -NewModel $target 2>&1 | Out-Null
    Copy-Item $tmp $f.FullName -Force
  }
  # re-verify
  $b2 = [System.IO.File]::ReadAllBytes($f.FullName)
  $ids2 = GetIds $b2
  $ok = $true
  foreach ($h in $ids2.Hiers) { if ($h.ToUpper() -ne $target) { $ok = $false } }
  if (-not $ok) { throw ($f.Name + ': hier rename failed') }
  $patched++
  '{0,-22} HIER -> {1}   (was {2})' -f $f.Name, $target, (($ids.Hiers | Select-Object -Unique) -join ',')
}
''
"patched=$patched  already-correct=$skipped"
