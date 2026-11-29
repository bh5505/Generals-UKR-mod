# UiCompare.ps1 - put base cameo next to the built cameo at 1:1 and 8x, for judging.
param(
  [string]$Manifest = 'C:\Users\libby\Default Project\mod\work\ui\manifest.tsv',
  [string]$BaseDir = 'C:\Users\libby\Default Project\mod\work\ui\base',
  [string]$BuiltTga = 'C:\Users\libby\Default Project\mod\uk\Art\Textures\ukr_ui_cameos.tga',
  [string]$Out = 'C:\Users\libby\Default Project\mod\work\ui\crop\compare.png',
  [int]$CellsPerRow = 8,
  [string]$Only = ''
)
$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot 'UiCameo.ps1')

$rows = @()
foreach ($line in [System.IO.File]::ReadLines($Manifest)) {
  if ($line -match '^name') { continue }
  $p = $line -split "`t"
  if ($p.Count -lt 11) { continue }
  if ($Only -and $p[0] -notmatch $Only) { continue }
  $rows += [pscustomobject]@{ Name = $p[0]; Texture = $p[1]; L = [int]$p[4]; T = [int]$p[5]; R = [int]$p[6]; B = [int]$p[7]; W=[int]$p[8]; H=[int]$p[9] }
}
$built = ReadTga $BuiltTga

$scale = 2    # 1:1-ish contact at 2x, plus we print a few at 8x separately
$cw = 60; $chh = 48
$cols = 4
$bmp = New-Object System.Drawing.Bitmap -ArgumentList @([int]($cw*$scale*2*$cols + 16), [int]($chh*$scale*[Math]::Ceiling($rows.Count/$cols) + 16))
$gfx = [System.Drawing.Graphics]::FromImage($bmp)
$gfx.Clear([System.Drawing.Color]::FromArgb(255,16,16,20))
$idx = 0
foreach ($r in $rows) {
  $col = $idx % $cols
  $row = [int][Math]::Floor($idx / $cols)
  $base = CLoadBase $BaseDir $r.Texture $r.L $r.T $r.R $r.B
  # find the built cell
  $bidx = $idx
  $bx = 1 + ($bidx % $CellsPerRow) * 62
  $by = 1 + [int][Math]::Floor($bidx / $CellsPerRow) * 50
  for ($y = 0; $y -lt $chh; $y++) {
    for ($x = 0; $x -lt $cw; $x++) {
      # base
      $cb = $base.Px[$y * $cw + $x]
      $pb = New-Object System.Drawing.SolidBrush -ArgumentList ([System.Drawing.Color]::FromArgb(255, (($cb -shr 16) -band 0xFF), (($cb -shr 8) -band 0xFF), ($cb -band 0xFF)))
      $ox = ($col * $cw * 2 + 4) * $scale; $oy = ($row * $chh + 4) * $scale
      $gfx.FillRectangle($pb, ($ox + $x*$scale), ($oy + $y*$scale), $scale, $scale)
      $pb.Dispose()
      # built
      $cc = $built.Px[($by+$y) * $built.W + ($bx+$x)]
      $aa = ($cc -shr 24) -band 0xFF
      if ($aa -gt 0) {
        $pc = New-Object System.Drawing.SolidBrush -ArgumentList ([System.Drawing.Color]::FromArgb(255, (($cc -shr 16) -band 0xFF), (($cc -shr 8) -band 0xFF), ($cc -band 0xFF)))
        $gfx.FillRectangle($pc, ($ox + ($cw + $x)*$scale), ($oy + $y*$scale), $scale, $scale)
        $pc.Dispose()
      }
    }
  }
  $idx++
}
$gfx.Dispose()
$bmp.Save($Out, [System.Drawing.Imaging.ImageFormat]::Png)
$bmp.Dispose()
"wrote $Out  ($($rows.Count) pairs, base|built)"
