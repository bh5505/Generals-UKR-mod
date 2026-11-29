# ReliveryCloth.ps1 - de-flag the shared cloth textures.
#
# WHY: the original livery pass applied a vertical blue->yellow gradient keyed to luminance. On large
# flat cloth surfaces (tarps, awnings, netting, banners) that produces LITERALLY THE FLAG:
#   ukr_utcloth.tga  top rgb(0,85,179) / bottom rgb(215,193,21)
# It textures 37 shipped models. ukr_utcloth2_d = 34 models, ukr_utcloth2_e = 14 models.
# Blue-and-yellow tarps on every hut is the single most literal instance of "we painted the GLA".
#
# FIX: keep the LUMINANCE (all the fold/shading detail) and re-map the hue to olive canvas, with only
# a small blue/yellow identification flash retained - real kit is marked, not dyed.
#
# Design law: DES-01 heterogeneity is the aesthetic, L1; colour alone is not identity.
param(
  [string]$Dir = 'C:\Users\libby\Default Project\mod\uk\Art\Textures',
  [string[]]$Names = @('ukr_utcloth', 'ukr_utcloth2_d', 'ukr_utcloth2_e'),
  [string]$BackupDir = 'C:\Users\libby\Default Project\mod\work\tex-backup-flagwash',
  [switch]$DryRun
)
$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot 'DdsOps.ps1')
New-Item -ItemType Directory -Force $BackupDir | Out-Null

# olive canvas target (matte, slightly warm-grey) - see WAR-ART-DIRECTION palette
$olkR = 104; $olkG = 106; $olkB = 82

foreach ($n in $Names) {
  $p = Join-Path $Dir ($n + '.tga')
  if (-not (Test-Path $p)) { "$n : MISSING, skipped"; continue }
  Copy-Item $p (Join-Path $BackupDir ($n + '.tga')) -Force
  $r = ReadTga $p
  $w = $r.W; $h = $r.H; $px = $r.Px
  $out = New-Object 'int[]' ($w * $h)

  for ($y = 0; $y -lt $h; $y++) {
    for ($x = 0; $x -lt $w; $x++) {
      $i = $y * $w + $x
      $c = $px[$i]
      $a = ($c -shr 24) -band 0xFF
      $rr = ($c -shr 16) -band 0xFF
      $gg = ($c -shr 8) -band 0xFF
      $bb = $c -band 0xFF
      # luminance carries the fold/shading detail; keep it
      $L = (0.299 * $rr + 0.587 * $gg + 0.114 * $bb) / 255.0
      # re-tint to olive, scaled by luminance (so creases and folds survive)
      $nr = [int]($olkR * $L)
      $ng = [int]($olkG * $L)
      $nb = [int]($olkB * $L)
      if ($nr -gt 255) { $nr = 255 }; if ($ng -gt 255) { $ng = 255 }; if ($nb -gt 255) { $nb = 255 }
      $out[$i] = ($a -shl 24) -bor ($nr -shl 16) -bor ($ng -shl 8) -bor $nb
    }
  }

  # keep ONE small identification flash (stencil chip) so the cloth still reads as Ukrainian kit,
  # not generic. 16x8 px blue over yellow, in a corner where a stencil would plausibly sit.
  $fx = [int]($w * 0.06); $fy = [int]($h * 0.06)
  for ($i = 0; $i -lt 16; $i++) {
    for ($j = 0; $j -lt 4; $j++) {
      $out[($fy + $j) * $w + ($fx + $i)] = (0xFF -shl 24) -bor (0x00 -shl 16) -bor (0x57 -shl 8) -bor 0xB7
      $out[($fy + 4 + $j) * $w + ($fx + $i)] = (0xFF -shl 24) -bor (0xFF -shl 16) -bor (0xD7 -shl 8) -bor 0x00
    }
  }

  if (-not $DryRun) {
    $bytes = WriteTga32 $p $w $h $out
    '{0,-22} {1,4}x{2,-4} reliveried to olive ({3} bytes)' -f $n, $w, $h, $bytes
  } else {
    '{0,-22} {1,4}x{2,-4} WOULD relivery' -f $n, $w, $h
  }
}
''
'backups: ' + $BackupDir
