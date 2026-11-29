$ErrorActionPreference = 'Stop'
$w = 'C:\Users\libby\Default Project'
. "$w\tools\DdsOps.ps1"

function Hdr($p) {
  $b = [System.IO.File]::ReadAllBytes($p)
  $wd = [int]$b[12] -bor ([int]$b[13] -shl 8); $ht = [int]$b[14] -bor ([int]$b[15] -shl 8)
  return ("desc=0x{0:X2} {1}x{2} bpp={3} bytes={4}" -f $b[17], $wd, $ht, $b[16], $b.Length)
}

# star signature: gold mask, count connected components, report the largest-inner one's
# geometry. A 5-point star has exactly 2 components when hollow, or 1 filled.
function StarSig([string]$path) {
  $img = ReadTga $path
  $W=$img.W;$H=$img.H;$px=$img.Px
  $mask = New-Object 'bool[]' ($W*$H)
  for ($i=0;$i -lt $px.Length;$i++){
    $p=$px[$i]; $r=($p -shr 16)-band 0xFF; $g=($p -shr 8)-band 0xFF; $b=$p -band 0xFF
    if (($r -gt 130) -and ($g -gt 100) -and ($b -lt 135) -and (($r-$b) -gt 60)) { $mask[$i]=$true }
  }
  $lab = New-Object 'int[]' ($W*$H); $n=0; $sizes=@()
  for ($s=0;$s -lt $mask.Length;$s++){
    if (-not $mask[$s] -or $lab[$s] -ne 0){continue}
    $n++; $q=New-Object System.Collections.Generic.Queue[int]; $q.Enqueue($s); $lab[$s]=$n; $c=0
    while($q.Count -gt 0){
      $i=$q.Dequeue(); $c++; $y=[int][math]::Floor($i/$W); $x=$i-$y*$W
      if($x -gt 0   -and $mask[$i-1]  -and $lab[$i-1] -eq 0){$lab[$i-1]=$n; $q.Enqueue($i-1)}
      if($x -lt $W-1 -and $mask[$i+1]  -and $lab[$i+1] -eq 0){$lab[$i+1]=$n; $q.Enqueue($i+1)}
      if($y -gt 0   -and $mask[$i-$W] -and $lab[$i-$W] -eq 0){$lab[$i-$W]=$n; $q.Enqueue($i-$W)}
      if($y -lt $H-1 -and $mask[$i+$W] -and $lab[$i+$W] -eq 0){$lab[$i+$W]=$n; $q.Enqueue($i+$W)}
    }
    $sizes += $c
  }
  $sizes = $sizes | Sort-Object -Descending
  return ("$([System.IO.Path]::GetFileName($path)): $(Hdr $path)  goldComponents=$n  sizes=$(($sizes | Select-Object -First 6) -join ',')")
}

StarSig "$w\mod\work\art\backup-grokopt\ukr_cb_logo.tga"
StarSig "$w\mod\uk\Art\Textures\ukr_cb_logo.tga"
StarSig "$w\mod\work\art\backup-grokopt\ukr_ui_factionpage.tga"
StarSig "$w\mod\uk\Art\Textures\ukr_ui_factionpage.tga"
