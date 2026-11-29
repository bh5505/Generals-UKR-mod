# HierCollide.ps1 - report hierarchy names our UKR w3d files declare that ALSO exist
# as hierarchy names in base game w3d files. Such a name is rejected at load
# (htreemgr.cpp:113) and our geometry binds to a foreign skeleton.
param(
  [string]$ShipDir  = 'C:\Users\libby\Default Project\mod\uk\Art\W3D',
  [string]$HlodList = 'C:\Users\libby\Default Project\mod\work\hlodnames.txt'
)
$ErrorActionPreference = 'Stop'
function U32([byte[]]$d, [int]$o) { return ([int]$d[$o]) -bor ([int]$d[$o+1] -shl 8) -bor ([int]$d[$o+2] -shl 16) -bor ([int]$d[$o+3] -shl 24) }
function Str([byte[]]$d, [int]$o, [int]$n) { $e = $o; while ($e -lt ($o + $n) -and $d[$e] -ne 0) { $e++ }; [System.Text.Encoding]::ASCII.GetString($d, $o, $e - $o) }

# base hierarchy names, taken from the verified HLOD dump (col1 = HLOD name; col3 = file).
# For base files HIER name == HLOD name in practice; we also seed with filename stems.
$baseNames = @{}
foreach ($l in (Get-Content $HlodList)) {
  $parts = $l -split '\s*\|\s*'
  if ($parts.Count -ge 3) {
    $baseNames[$parts[0].Trim().ToUpper()] = $parts[2].Trim()
    $stem = ($parts[2].Trim() -replace '^.*[\\/]', '') -replace '\.w3d$', ''
    $baseNames[$stem.ToUpper()] = $parts[2].Trim()
  }
}
"base hierarchy/HLOD names known: $($baseNames.Count)"
''
$bad = 0
foreach ($f in (Get-ChildItem $ShipDir -Filter '*.w3d' | Sort-Object Name)) {
  $b = [System.IO.File]::ReadAllBytes($f.FullName)
  $hiers = New-Object System.Collections.Generic.List[string]
  $hlod = $null
  function W([int]$start, [int]$end) {
    $p = $start
    while ($p + 8 -le $end) {
      $cid = U32 $b $p
      $raw = U32 $b ($p + 4)
      $size = $raw -band 0x7FFFFFFF
      $data = $p + 8
      if ($size -le 0) { break }
      if (($data + $size) -gt $end) { break }
      if ($cid -eq 0x101 -and $size -ge 24) { $script:hiers.Add((Str $b ($data + 4) 16)) }
      elseif ($cid -eq 0x701 -and $size -ge 40) { $script:hlod = (Str $b ($data + 8) 16) }
      elseif ($raw -band 0x80000000) { W $data ($data + $size) }
      $p = $data + $size
    }
  }
  $script:hiers = $hiers; $script:hlod = $null
  W 0 $b.Length
  $conflict = $false
  foreach ($h in $hiers) {
    if ($baseNames.ContainsKey($h.ToUpper())) { $conflict = $true }
  }
  if ($conflict) {
    $bad++
    '{0,-22} CONFLICT  hiers=[{1}]' -f $f.Name, ($hiers -join ',')
    foreach ($h in $hiers) {
      if ($baseNames.ContainsKey($h.ToUpper())) { '       ! ' + $h + '  owned by ' + $baseNames[$h.ToUpper()] }
    }
  } else {
    '{0,-22} ok  hier=[{1}]' -f $f.Name, ($hiers -join ',')
  }
}
''
"files with hierarchy name conflicts: $bad"
