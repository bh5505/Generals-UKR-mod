# AD7-verify.ps1 - (a) census table, (b) is the live 48 the AI render or the real photo?
$ErrorActionPreference = 'Stop'
$root = 'C:\Users\libby\Default Project'

function ReadTgaTop([string]$p) {
  $b = [System.IO.File]::ReadAllBytes($p)
  $w  = [int]$b[12] -bor ([int]$b[13] -shl 8)
  $h  = [int]$b[14] -bor ([int]$b[15] -shl 8)
  $div = [int]([int]$b[16] / 8); $top = [bool](([int]$b[17]) -band 0x20)
  $off = 18
  if ($b[0] -ne 0) { $off += [int]$b[0] }
  if ($b[1] -ne 0) { $off += ([int]$b[5] -bor ([int]$b[6] -shl 8)) * $div }
  $rgb = New-Object byte[] ($w*$h*3)
  for ($y=0; $y -lt $h; $y++) {
    $sy = if ($top) { $y } else { $h-1-$y }
    $srow = $off + $sy*$w*$div; $drow = $y*$w*3
    for ($x=0; $x -lt $w; $x++) {
      $i = $srow + $x*$div
      $rgb[$drow+$x*3]=$b[$i+2]; $rgb[$drow+$x*3+1]=$b[$i+1]; $rgb[$drow+$x*3+2]=$b[$i]
    }
  }
  return [pscustomobject]@{ W=$w; H=$h; RGB=$rgb }
}
function LumAt($t,$x,$y) { $i=($y*$t.W+$x)*3; return 0.2126*$t.RGB[$i]+0.7152*$t.RGB[$i+1]+0.0722*$t.RGB[$i+2] }
function ColsAt($t,$x,$y) { $i=($y*$t.W+$x)*3; return (($t.RGB[$i] -shl 16) -bor ($t.RGB[$i+1] -shl 8) -bor $t.RGB[$i+2]) }

function Census([string]$p,[string]$label) {
  $t = ReadTgaTop $p
  $set = New-Object 'System.Collections.Generic.HashSet[int]'
  $s=0.0;$s2=0.0;$n=0;$mn=255.0;$mx=0.0
  for ($y=0;$y -lt $t.H;$y++){ for($x=0;$x -lt $t.W;$x++){
    [void]$set.Add((ColsAt $t $x $y)); $L=LumAt $t $x $y
    $s+=$L; $s2+=$L*$L; $n++; if($L -lt $mn){$mn=$L}; if($L -gt $mx){$mx=$L} } }
  $mean=$s/$n; $v=($s2/$n)-($mean*$mean); if($v -lt 0){$v=0}
  $corner = ColsAt $t 3 3
  $md5=(Get-FileHash $p -Algorithm MD5).Hash.Substring(0,8)
  Write-Host ('{0,-36} {1,3}x{2,-3} cols={3,6} L:{4,5:N0}..{5,5:N0} mean={6,5:N1} sd={7,5:N1} md5={8}' -f `
    $label,$t.W,$t.H,$set.Count,$mn,$mx,$mean,[Math]::Sqrt($v),$md5)
  return $t
}

'=== CENSUS (full canvas) ==='
$z48  = Census (Join-Path $root 'mod\uk\Art\Textures\ZelenskyPortrait_48.tga')  'ZelenskyPortrait_48 LIVE'
$z192 = Census (Join-Path $root 'mod\uk\Art\Textures\ZelenskyPortrait_192.tga') 'ZelenskyPortrait_192 LIVE'
$h48  = Census (Join-Path $root 'mod\uk\Art\Textures\HromPortrait_48.tga')      'HromPortrait_48 LIVE'
$h192 = Census (Join-Path $root 'mod\uk\Art\Textures\HromPortrait_192.tga')     'HromPortrait_192 LIVE'
$m48  = Census (Join-Path $root 'mod\uk\Art\Textures\MelnykPortrait_48.tga')    'MelnykPortrait_48 LIVE'
$m192 = Census (Join-Path $root 'mod\uk\Art\Textures\MelnykPortrait_192.tga')   'MelnykPortrait_192 LIVE'
Census (Join-Path $root 'mod\work\round6\backup-ZelenskyPortrait.PRE-PHOTO.tga')     'backup PRE-PHOTO 48 (old)'
Census (Join-Path $root 'mod\work\round6\backup-ZelenskyPortrait_48.PRE-PHOTO.tga')  'backup PRE-PHOTO 48 v2'
Census (Join-Path $root 'mod\work\round6\backup-ZelenskyPortrait_192.PRE-PHOTO.tga') 'backup PRE-PHOTO 192 v2'
Census (Join-Path $root 'mod\uk\Art\Textures\ZelenskyPortrait.tga')                  'ZelenskyPortrait.tga (48)'

''
'=== IS THE LIVE 48 THE AI 192, OR THE OLD PHOTO 48? ==='
# reference A: the live 192 downscaled to 48 (nearest, 192/48 = 4 -> exact block average ok)
# reference B: backup PRE-PHOTO 48 art (48x48 canvas)
$oldA = $null
$candA = Join-Path $root 'mod\work\round6\backup-ZelenskyPortrait.PRE-PHOTO.tga'
if (Test-Path $candA) { $oldA = ReadTgaTop $candA }
$oldB = $null
$candB = Join-Path $root 'mod\work\round6\backup-ZelenskyPortrait_48.PRE-PHOTO.tga'
if (Test-Path $candB) { $oldB = ReadTgaTop $candB }

function MeanAbsDiff48($live, $ref) {
  # both sampled over the 48x48 window at 0,0 of their own canvas, box-averaged to 24x24 to be scale fair
  $sum=0.0; $n=0
  for ($y=0;$y -lt 24;$y++){ for($x=0;$x -lt 24;$x++){
    $lv=0.0; $rv=0.0
    for($dy=0;$dy -lt 2;$dy++){ for($dx=0;$dx -lt 2;$dx++){
      $lv += LumAt $live (($x*2+$dx)) ($y*2+$dy)
      $rv += LumAt $ref  (($x*2+$dx)) ($y*2+$dy) } }
    $sum += [Math]::Abs(($lv/4)-($rv/4)); $n++ } }
  return $sum/$n
}
# reference C: live 192 downscaled 4:1 into 48
$ref192 = New-Object byte[] (48*48*3)
for ($y=0;$y -lt 48;$y++){ for($x=0;$x -lt 48;$x++){
  $r=0.0;$g=0.0;$b=0.0
  for($dy=0;$dy -lt 4;$dy++){ for($dx=0;$dx -lt 4;$dx++){
    $i=((($y*4+$dy)*$z192.W)+($x*4+$dx))*3
    $r+=$z192.RGB[$i]; $g+=$z192.RGB[$i+1]; $b+=$z192.RGB[$i+2] } }
  $o=($y*48+$x)*3
  $ref192[$o]=[byte]($r/16); $ref192[$o+1]=[byte]($g/16); $ref192[$o+2]=[byte]($b/16) } }
$t192d = [pscustomobject]@{ W=48; H=48; RGB=$ref192 }

Write-Host ('  live 48  vs  192-downscaled-to-48 (AI render)   mean|dL| = {0,6:N1}' -f (MeanAbsDiff48 $z48 $t192d))
if ($oldA) { Write-Host ('  live 48  vs  backup PRE-PHOTO 48 (real photo)  mean|dL| = {0,6:N1}' -f (MeanAbsDiff48 $z48 $oldA)) }
if ($oldB) { Write-Host ('  live 48  vs  backup PRE-PHOTO 48 v2              mean|dL| = {0,6:N1}' -f (MeanAbsDiff48 $z48 $oldB)) }
if ($oldA) { Write-Host ('  192-down vs  backup PRE-PHOTO 48 (real photo)   mean|dL| = {0,6:N1}' -f (MeanAbsDiff48 $t192d $oldA)) }
