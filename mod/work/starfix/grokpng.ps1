$ErrorActionPreference='Stop'
$ROOT='C:\Users\libby\Default Project'
Add-Type -AssemblyName System.Drawing

function PngShape([string]$path){
  $bmp=[System.Drawing.Bitmap]::FromFile($path)
  $w=$bmp.Width;$h=$bmp.Height
  Write-Output "===== $([System.IO.Path]::GetFileName($path))  ${w}x${h} ====="
  # classify: goldish / blueish / dark / other
  $cols=$w; $rows=$h
  $sx=[math]::Max(1,[int]($w/$cols)); $sy=[math]::Max(1,[int]($h/$rows))
  for($y=0;$y -lt $h;$y+=$sy){
    $s=''
    for($x=0;$x -lt $w;$x+=$sx){
      $c=$bmp.GetPixel($x,$y)
      if($c.A -lt 40){ $s+=' '; continue }
      $r=$c.R;$g=$c.G;$b=$c.B
      if($r -gt 130 -and $g -gt 100 -and $b -lt 135 -and ($r-$b) -gt 60){ $s+='G' }
      elseif($b -gt $r+25 -and $b -gt 55){ $s+='B' }
      elseif((0.299*$r+0.587*$g+0.114*$b) -lt 70){ $s+='.' }
      else { $s+='o' }
    }
    Write-Output $s
  }
  Write-Output ""
  $bmp.Dispose()
}
PngShape (Join-Path $ROOT 'mod\work\art\grok-opt\UkrCB_Logo.png')
