# W3DSubResolve.ps1 - verify every 0x704 sub-object name in a w3d matches a 0x1F mesh name in the same file
param([Parameter(Mandatory=$true)][string]$Dir, [string]$Filter = 'UKR*.w3d')
$ErrorActionPreference = 'Stop'
$files = Get-ChildItem $Dir -Filter $Filter | Sort-Object Name
$fail = 0
foreach ($f in $files) {
  $b = [System.IO.File]::ReadAllBytes($f.FullName)
  function U32y([byte[]]$d, [int]$o) { return ([int]$d[$o]) -bor ([int]$d[$o+1] -shl 8) -bor ([int]$d[$o+2] -shl 16) -bor ([int]$d[$o+3] -shl 24) }
  function StrAty([byte[]]$d, [int]$o, [int]$n) { $e = $o; while ($e -lt ($o + $n) -and $d[$e] -ne 0) { $e++ }; [System.Text.Encoding]::ASCII.GetString($d, $o, $e - $o) }
  $meshes = @{}
  $subs = New-Object System.Collections.Generic.List[string]
  function WalkY([int]$start, [int]$end) {
    $p = $start
    while ($p + 8 -le $end) {
      $cid = U32y $b $p
      $raw = U32y $b ($p + 4)
      $size = $raw -band 0x7FFFFFFF
      $data = $p + 8
      if ($size -le 0) { break }
      if (($data + $size) -gt $end) { break }
      if ($cid -eq 0x1F -and $size -ge 108) { $meshes[(StrAty $b ($data + 8) 16).ToUpper()] = 1 }
      elseif ($cid -eq 0x704 -and $size -ge 36) { $subs.Add(((StrAty $b ($data + 4) 32).ToUpper())) }
      elseif ($raw -band 0x80000000) { WalkY $data ($data + $size) }
      $p = $data + $size
    }
  }
  WalkY 0 $b.Length
  $bad = 0
  foreach ($s in $subs) { if (-not $meshes.ContainsKey($s)) { '  UNRESOLVED SUB: ' + $s; $bad++ } }
  if ($bad -gt 0) { $fail++ }
  ('{0,-24} subs={1} meshes={2}  {3}' -f $f.Name, $subs.Count, $meshes.Count, $(if ($bad -eq 0) { 'OK' } else { 'FAIL' }))
}
if ($fail -gt 0) { throw ($fail.ToString() + ' files with unresolved sub-objects') }
'ALL SUB-OBJECTS RESOLVE WITHIN FILE'
