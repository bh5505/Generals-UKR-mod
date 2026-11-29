# R04-AnimScan.ps1 - does a model file carry ANIMATION chunks (0x200) with poses, and can we
# read named anims? Report chunk inventory per file so posing is a decision, not a guess.
param([string[]]$Models = @())
$ErrorActionPreference = 'Stop'
function U32([byte[]]$d, [int]$o) {
  return ([int64]$d[$o]) -bor ([int64]$d[$o+1] -shl 8) -bor ([int64]$d[$o+2] -shl 16) -bor ([int64]$d[$o+3] -shl 24)
}
$known = @{
  0x1F='MESH'; 0x2='VERTICES'; 0x20='TRIANGLES'; 0x30='MATERIAL'; 0x32='TEXTURE_NAME'
  0x100='HIERARCHY'; 0x101='HIER_HEADER'; 0x102='PIVOTS'; 0x103='FIXUPS'
  0x200='ANIMATION'; 0x201='ANIM_HEADER'; 0x202='ANIM_CHANNEL'; 0x203='ANIM_BIT_CHANNEL'
  0x204='ANIM_DATA'; 0x205='ANIM_BIT_DATA'; 0x700='HLOD'; 0x701='HLOD_HEADER'; 0x704='HLOD_SUB'
  0x0E='VERTEX_INFLUENCE'; 0x38='SHADERS'; 0x48='TEXTURE_STAGE'; 0x49='FACE_TEXID'; 0x4A='TEXCOORDS'
}
foreach ($m in $Models) {
  if (-not (Test-Path $m)) { Write-Host ('MISSING ' + $m); continue }
  $b = [IO.File]::ReadAllBytes($m)
  $counts = @{}
  $animNames = New-Object System.Collections.Generic.List[string]
  $script:Bytes = $b; $script:Counts = $counts; $script:AnimNames = $animNames
  function Walk([int]$pos, [int]$end) {
    $b2 = $script:Bytes
    while (($pos + 8) -le $end) {
      $cid = U32 $b2 $pos
      $raw = U32 $b2 ($pos + 4)
      $hasKids = [bool](($raw -band 0x80000000L) -ne 0)
      $size = $raw -band 0x7FFFFFFFL
      $data = $pos + 8
      $cend = $data + $size
      if ($cend -gt $end) { break }
      if ($script:Counts.ContainsKey($cid)) { $script:Counts[$cid]++ } else { $script:Counts[$cid] = 1 }
      if ($cid -eq 0x201 -and $size -ge 16) {
        $s = [Text.Encoding]::ASCII.GetString($b2, $data, [Math]::Min(16, $size))
        $z = $s.IndexOf([char]0); if ($z -ge 0) { $s = $s.Substring(0, $z) }
        $script:AnimNames.Add($s)
      }
      if ($hasKids) { Walk $data $cend }
      $pos = $cend
    }
  }
  Walk 0 $b.Length
  $desc = @()
  foreach ($k in ($counts.Keys | Sort-Object)) {
    $nm = ('0x{0:X}' -f $k)
    if ($known.ContainsKey([int]$k)) { $nm = $known[[int]$k] }
    $desc += ('{0}x{1}' -f $nm, $counts[$k])
  }
  Write-Host ('')
  Write-Host ('FILE ' + (Split-Path $m -Leaf) + '  ' + [int]($b.Length/1024) + ' KB')
  Write-Host ('  chunks: ' + ($desc -join ' '))
  if ($animNames.Count) { Write-Host ('  ANIM names: ' + ($animNames -join ', ')) }
  else { Write-Host '  ANIM names: none' }
}
