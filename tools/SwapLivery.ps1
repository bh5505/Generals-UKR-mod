# SwapLivery.ps1 - fix the livery artist's systematic blue<->yellow palette swap.
# Remaps yellow-family pixels to luminance-matched #0057B7 and blue-family pixels to
# luminance-matched #FFD700; concrete/seams/stains/AA untouched. Rewrites the TGA and
# re-emits the PNG source. Self-verifies by re-reading and re-classifying.
$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.Drawing
. (Join-Path $PSScriptRoot 'DdsOps.ps1')

$tgaDir = 'C:\Users\libby\Default Project\mod\uk\Art\Textures'
$pngDir = 'C:\Users\libby\Default Project\mod\artwork\livery'

$Lyellow = 0.2126 * 255 + 0.7152 * 215 + 0.0722 * 0   # #FFD700
$Lblue   = 0.2126 * 0   + 0.7152 * 87  + 0.0722 * 183 # #0057B7
"Lyellow=$([Math]::Round($Lyellow, 2)) Lblue=$([Math]::Round($Lblue, 2))"

# tga name -> source png name (from foldmap-cc.tsv)
$pairs = @(
  @('ukr_utwall.tga',        'wall_128.png'),
  @('ukr_utwall_d.tga',      'wall_128.png'),
  @('ukr_utwall2.tga',       'wall_128.png'),
  @('ukr_utwall2_d.tga',     'wall_e_128.png'),
  @('ukr_utwalleg.tga',      'walleg_128.png'),
  @('ukr_utwallg.tga',       'wallg_128.png'),
  @('ukr_utwallg_d.tga',     'wallg_d_128.png'),
  @('ukr_utwallg_e.tga',     'wallg_e_128.png'),
  @('ukr_utwallg_n.tga',     'wallg_n_128.png'),
  @('ukr_ntbarracksslab.tga','slab_128.png'),
  @('ukr_ubpalslab_e.tga',   'slab_128.png'),
  @('ukr_utslab03.tga',      'slab03_256.png'),
  @('ukr_utslab03_d.tga',    'slab_d_128.png'),
  @('ukr_utslab03_e.tga',    'slab_e_128.png'),
  @('ukr_utdoor.tga',        'door_128.png'),
  @('ukr_utconcroof.tga',    'roof_128.png'),
  @('ukr_utconcroof_d.tga',  'roof_d_128.png'),
  @('ukr_utconcroof_e.tga',  'roof_e_128.png'),
  @('ukr_ubdome.tga',        'dome_128.png'),
  @('ukr_ubdome_d.tga',      'dome_d_128.png'),
  @('ukr_utcolumn.tga',      'column_128.png'),
  @('ukr_utcolumn_e.tga',    'column_e_128.png'),
  @('ukr_utwoodstake.tga',   'woodstake_128.png'),
  @('ukr_utlilwall_d.tga',   'lilwall_d_128x32.png'),
  @('ukr_utlilwall_f.tga',   'lilwall_f_128x32.png'),
  @('ukr_utgrill.tga',       'grill_128.png'),
  @('ukr_ntmetalbits01.tga', 'metalbits_128.png'),
  @('ukr_ntmetalbits02.tga', 'metalbits02_128.png')
)

foreach ($pair in $pairs) {
  $tga = $pair[0]; $pngName = $pair[1]
  $p = Join-Path $tgaDir $tga
  $r = ReadTga $p
  $w = $r.W; $h = $r.H
  $px = $r.Px
  $swY = 0; $swB = 0
  for ($i = 0; $i -lt $px.Length; $i++) {
    $v = $px[$i]
    $a = ($v -shr 24) -band 0xFF
    if ($a -eq 0) { continue }
    $rr = ($v -shr 16) -band 0xFF
    $gg = ($v -shr 8) -band 0xFF
    $bb = $v -band 0xFF
    if (($rr -ge $gg) -and ($gg -ge $bb) -and (($rr - $bb) -ge 40)) {
      # yellow family -> blue, luminance matched
      $lum = 0.2126 * $rr + 0.7152 * $gg + 0.0722 * $bb
      $k = $lum / $Lyellow
      $ng = [Math]::Min(255, [int][Math]::Round(87 * $k))
      $nb = [Math]::Min(255, [int][Math]::Round(183 * $k))
      $px[$i] = ($a -shl 24) -bor ($ng -shl 8) -bor $nb
      $swY++
    } elseif (($bb -ge $gg) -and ($bb -ge $rr) -and (($bb - $rr) -ge 20)) {
      # blue family -> yellow, luminance matched
      $lum = 0.2126 * $rr + 0.7152 * $gg + 0.0722 * $bb
      $k = $lum / $Lblue
      $nr = [Math]::Min(255, [int][Math]::Round(255 * $k))
      $ng = [Math]::Min(255, [int][Math]::Round(215 * $k))
      $px[$i] = ($a -shl 24) -bor ($nr -shl 16) -bor ($ng -shl 8)
      $swB++
    }
  }
  $sz = WriteTga32 $p $w $h $px

  # re-emit PNG source (top-down ARGB -> BGRA buffer)
  $bmp = New-Object System.Drawing.Bitmap($w, $h, [System.Drawing.Imaging.PixelFormat]::Format32bppArgb)
  $rect = New-Object System.Drawing.Rectangle(0, 0, $w, $h)
  $bd = $bmp.LockBits($rect, [System.Drawing.Imaging.ImageLockMode]::WriteOnly, [System.Drawing.Imaging.PixelFormat]::Format32bppArgb)
  $buf = New-Object byte[] ($w * 4 * $h)
  for ($i = 0; $i -lt $px.Length; $i++) {
    $v = $px[$i]
    $o = $i * 4
    $buf[$o] = [byte]($v -band 0xFF)
    $buf[$o + 1] = [byte](($v -shr 8) -band 0xFF)
    $buf[$o + 2] = [byte](($v -shr 16) -band 0xFF)
    $buf[$o + 3] = [byte](($v -shr 24) -band 0xFF)
  }
  [System.Runtime.InteropServices.Marshal]::Copy($buf, 0, $bd.Scan0, $buf.Length) | Out-Null
  $bmp.UnlockBits($bd)
  $pngPath = Join-Path $pngDir $pngName
  $bmp.Save($pngPath, [System.Drawing.Imaging.ImageFormat]::Png)
  $bmp.Dispose()

  # verify: re-read TGA and re-classify
  $r2 = ReadTga $p
  $blue = 0; $yellow = 0; $tot = $r2.Px.Count
  foreach ($v in $r2.Px) {
    $a = ($v -shr 24) -band 0xFF
    if ($a -lt 16) { continue }
    $rr = ($v -shr 16) -band 0xFF
    $gg = ($v -shr 8) -band 0xFF
    $bb = $v -band 0xFF
    if (($bb -ge $rr) -and ($bb -ge $gg) -and (($bb - [Math]::Max($rr, $gg)) -ge 20)) { $blue++ }
    elseif (($rr -ge $gg) -and ($rr -ge $bb) -and (($rr - $bb) -ge 40) -and ($bb -le (0.4 * $gg))) { $yellow++ }
  }
  "  {0,-24} swapped Y->B {1,6}  B->Y {2,6}   now blue={3,5:0.00}% yellow={4,5:0.00}%" -f $tga, $swY, $swB, ($blue * 100.0 / $tot), ($yellow * 100.0 / $tot)
}
"SwapLivery done"
