# montage_roundel.ps1 - side-by-side comparison of roundel variants, all at the same zoom.
param(
  [string[]]$Files,          # full paths, in order
  [string[]]$Labels,
  [string]$Out,
  [int]$Z = 4,
  [int]$X0 = 10, [int]$Y0 = 6, [int]$CW = 120, [int]$CH = 96
)
$ErrorActionPreference='Stop'
Add-Type -AssemblyName System.Drawing

function Load-Tga([string]$p){
  $bytes=[IO.File]::ReadAllBytes($p)
  $w=([int]$bytes[12] -bor ([int]$bytes[13] -shl 8)); $h=([int]$bytes[14] -bor ([int]$bytes[15] -shl 8))
  $off=18+[int]$bytes[0]; $tp=[bool]([int]$bytes[17] -band 0x20)
  @{ W=$w;H=$h;B=$bytes;Off=$off;Top=$tp }
}
$n = $Files.Count
$W = ($CW*$Z + 8)*$n
$H = ($CH*$Z) + 22
$dst = New-Object System.Drawing.Bitmap -ArgumentList $W,$H
$g = [System.Drawing.Graphics]::FromImage($dst)
$g.Clear([System.Drawing.Color]::FromArgb(255,16,18,20))
$fontStyle = [System.Drawing.FontStyle]::Regular
$font = New-Object System.Drawing.Font -ArgumentList 'Consolas',([float]11),$fontStyle
$br = New-Object System.Drawing.SolidBrush -ArgumentList ([System.Drawing.Color]::FromArgb(255,230,232,235))
$i=0
foreach($f in $Files){
  $t = Load-Tga $f
  $dx = $i*($CW*$Z + 8)
  for($y=0;$y -lt $CH*$Z;$y++){
    $sy=$Y0+[int]($y/$Z); if($sy -lt 0){$sy=0}; if($sy -ge $t.H){$sy=$t.H-1}
    $row=if($t.Top){$sy}else{$t.H-1-$sy}
    for($x=0;$x -lt $CW*$Z;$x++){
      $sx=$X0+[int]($x/$Z); if($sx -lt 0){$sx=0}; if($sx -ge $t.W){$sx=$t.W-1}
      $o=$t.Off+($row*$t.W+$sx)*4
      $dst.SetPixel($dx+$x,$y,[System.Drawing.Color]::FromArgb(255,[int]$t.B[$o+2],[int]$t.B[$o+1],[int]$t.B[$o]))
    }
  }
  $g.DrawString($Labels[$i],$font,$br,[float]($dx+4),[float]($CH*$Z+1))
  $i++
}
$g.Dispose(); $font.Dispose(); $br.Dispose()
$dst.Save($Out,[System.Drawing.Imaging.ImageFormat]::Png); $dst.Dispose()
"$Out  $((Get-Item $Out).Length) bytes  ${W}x${H}  ($n panels @ ${Z}x)"
