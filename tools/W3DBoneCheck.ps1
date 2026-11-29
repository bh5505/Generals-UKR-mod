# W3DBoneCheck.ps1 - validate HLOD sub-object BoneIndex against the hierarchy pivot count,
# and verify every sub-object references a mesh that exists in the same file.
# An out-of-range bone index = geometry attached to a nonexistent bone (invisible model)
# and is a classic engine assert source.
param([Parameter(Mandatory=$true)][string]$Dir)
$ErrorActionPreference = 'Stop'
function U32([byte[]]$d, [int]$o) { return ([int]$d[$o]) -bor ([int]$d[$o+1] -shl 8) -bor ([int]$d[$o+2] -shl 16) -bor ([int]$d[$o+3] -shl 24) }
function StrAt([byte[]]$d, [int]$o, [int]$n) { $e = $o; while ($e -lt ($o + $n) -and $d[$e] -ne 0) { $e++ }; [System.Text.Encoding]::ASCII.GetString($d, $o, $e - $o) }

$totalBad = 0
foreach ($f in (Get-ChildItem $Dir -Filter '*.w3d' | Sort-Object Name)) {
  $b = [System.IO.File]::ReadAllBytes($f.FullName)
  $numPiv = -1
  $meshes = New-Object System.Collections.Generic.List[string]
  $subs = New-Object System.Collections.Generic.List[object]
  function Walk([int]$start, [int]$end) {
    $p = $start
    while ($p + 8 -le $end) {
      $cid = U32 $b $p
      $raw = U32 $b ($p + 4)
      $size = $raw -band 0x7FFFFFFF
      $data = $p + 8
      if ($size -le 0) { break }
      if (($data + $size) -gt $end) { break }
      if ($cid -eq 0x101 -and $size -ge 24) { $script:numPiv = (U32 $b ($data + 20)) }
      elseif ($cid -eq 0x1F -and $size -ge 108) { $meshes.Add((StrAt $b ($data + 8) 16)) }
      elseif ($cid -eq 0x704 -and $size -ge 36) {
        $bone = U32 $b $data
        $nm = StrAt $b ($data + 4) 32
        $subs.Add([pscustomobject]@{ Bone = $bone; Name = $nm })
      }
      elseif ($raw -band 0x80000000) { Walk $data ($data + $size) }
      $p = $data + $size
    }
  }
  $script:numPiv = -1
  Walk 0 $b.Length

  $issues = New-Object System.Collections.Generic.List[string]
  if ($script:numPiv -lt 0) { $issues.Add('no HIERARCHY chunk found') }
  $meshSet = @{}
  foreach ($m in $meshes) { $meshSet[$m.ToUpper()] = 1 }
  foreach ($s in $subs) {
    if ($script:numPiv -ge 0 -and $s.Bone -ge $script:numPiv) {
      $issues.Add(('bone {0} OUT OF RANGE (numPivots={1}) for sub {2}' -f $s.Bone, $script:numPiv, $s.Name))
    }
    if (-not $meshSet.ContainsKey($s.Name.ToUpper())) {
      $issues.Add('sub references missing mesh: ' + $s.Name)
    }
  }
  if ($issues.Count -eq 0) {
    '{0,-22} pivots={1,3} meshes={2,3} subs={3,3}  OK' -f $f.Name, $script:numPiv, $meshes.Count, $subs.Count
  } else {
    $totalBad++
    '{0,-22} pivots={1,3} meshes={2,3} subs={3,3}  {4} PROBLEM(S)' -f $f.Name, $script:numPiv, $meshes.Count, $subs.Count, $issues.Count
    $issues | Select-Object -First 5 | ForEach-Object { '      ! ' + $_ }
  }
}
''
'files with problems: ' + $totalBad
