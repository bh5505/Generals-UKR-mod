# =============================================================================
#  CONTACT SHEET - one montage of every audited subject. Each cell is a live rasterisation
#  of the shipped mesh, so the sheet can never drift out of date with the model.
#  Duplicate-geometry identities are labelled in warm red so the collapse is visible.
# =============================================================================
function Invoke-ContactSheet {
  param($Rows, [string]$Out, [int]$Scale = 2)
  Add-Type -AssemblyName System.Drawing
  . (Join-Path $script:Root 'tools\W3DRender.ps1')
  $texDir = Join-Path $script:Root 'mod\uk\Art\Textures'
  $w3dDir = Join-Path $script:Root 'mod\uk\Art\W3D'

  $ids = @($Rows | Where-Object { $_.GeomKey -ne 'MISSING' })
  $cw = 120; $ch = 96
  $cols = 8
  $nRows = [int][Math]::Ceiling($ids.Count / $cols)
  $pad = 6; $labH = 13
  $pw = $cw * $Scale
  $ph = $ch * $Scale
  $W = ($pw + $pad) * $cols + $pad
  $H = ($ph + $labH + $pad) * $nRows + $pad + 18
  $bmp = New-Object System.Drawing.Bitmap -ArgumentList $W, $H
  $gfx = [System.Drawing.Graphics]::FromImage($bmp)
  $gfx.Clear([System.Drawing.Color]::FromArgb(255, 18, 19, 22))
  $font = New-Object System.Drawing.Font -ArgumentList 'Consolas', 7
  $brush = New-Object System.Drawing.SolidBrush -ArgumentList ([System.Drawing.Color]::FromArgb(255, 220, 220, 216))
  $warn = New-Object System.Drawing.SolidBrush -ArgumentList ([System.Drawing.Color]::FromArgb(255, 240, 130, 100))
  $gfx.DrawString('RENDERER GEOMETRY CONTACT SHEET - every cell is a live rasterisation of the shipped mesh. RED label = duplicate geometry.', $font, $brush, $pad, 2)

  $dupIds = New-Object System.Collections.Generic.HashSet[string]
  $groups = $ids | Group-Object -Property GeomKey | Where-Object { $_.Count -gt 1 }
  foreach ($gr in $groups) { foreach ($it in $gr.Group) { [void]$dupIds.Add($it.Id) } }

  $i = 0
  $fails = 0
  foreach ($r0 in $ids) {
    $cx = ($i % $cols) * ($pw + $pad) + $pad
    $cy = 16 + [int][Math]::Floor($i / $cols) * ($ph + $labH + $pad)
    $lbl = '{0} {1}' -f $r0.Id, $r0.GeomKey.Substring(0, 6)
    $gfx.DrawString($lbl, $font, $(if ($dupIds.Contains($r0.Id)) { $warn } else { $brush }), ($cx + 1), $cy)
    # rasterise this subject at 240x192 then box-downsample to 120x96
    $modelPath = Join-Path $w3dDir $r0.Model
    if (Test-Path $modelPath) {
      try {
        $rr = Invoke-W3DRender -Model $modelPath -TexDir $texDir -W 240 -H 192 -Az 205 -El 28 -Fill 0.90 -Amb 0.55 -Key 0.78 -FillL 0.38 -Rim 0.32 -BgTone 1 -GroundBlur 0.85 -Sharpen 0.6 -Outline 1
        if ($rr.Px -ne $null -and $rr.Px.Length -eq (240*192*4)) {
          $small = [W3DRenderLib.Renderer]::Downsample2x($rr.Px, 240, 192)
          for ($y = 0; $y -lt 96; $y++) {
            for ($x = 0; $x -lt 120; $x++) {
              $o = ($y * 120 + $x) * 4
              $col = [System.Drawing.Color]::FromArgb(255, $small[$o], $small[$o + 1], $small[$o + 2])
              $rect = New-Object System.Drawing.Rectangle -ArgumentList ($cx + $x * $Scale), ($cy + $labH + $y * $Scale), $Scale, $Scale
              $gfx.FillRectangle((New-Object System.Drawing.SolidBrush -ArgumentList $col), $rect)
            }
          }
        } else { $fails++ }
      } catch { $fails++ }
    } else { $fails++ }
    $i++
  }
  $gfx.Dispose()
  $bmp.Save($Out, [System.Drawing.Imaging.ImageFormat]::Png)
  $bmp.Dispose()
  Write-Host ('contact sheet -> ' + $Out)
  Write-Host ('  ' + $W + 'x' + $H + ', ' + (Get-Item $Out).Length + ' B (' + [int]((Get-Item $Out).Length/1KB) + ' KB), ' + $ids.Count + ' cells rendered, ' + $fails + ' failures')
  return $fails
}

