# QaAllFold.ps1 - audit every shipped fold-in TGA against artist manifest values
$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot 'DdsOps.ps1')
$dir = 'C:\Users\libby\Default Project\mod\uk\Art\Textures'

$specs = @(
  @{ n = 'ukr_utwall.tga';      blue = 33.5; yellow = 9.7  },
  @{ n = 'ukr_utwall_d.tga';    blue = 33.5; yellow = 9.7  },
  @{ n = 'ukr_utwall2.tga';     blue = 33.5; yellow = 9.7  },
  @{ n = 'ukr_utwall2_d.tga';   blue = 34.1; yellow = 9.8  },
  @{ n = 'ukr_utwalleg.tga';    blue = 33.5; yellow = 9.6  },
  @{ n = 'ukr_utwallg.tga';     blue = 31.3; yellow = 9.7  },
  @{ n = 'ukr_utwallg_d.tga';   blue = 31.8; yellow = 9.8  },
  @{ n = 'ukr_utwallg_e.tga';   blue = 31.8; yellow = 9.8  },
  @{ n = 'ukr_utwallg_n.tga';   blue = 31.3; yellow = 9.7  },
  @{ n = 'ukr_ntbarracksslab.tga'; blue = 34.6; yellow = 10.0 },
  @{ n = 'ukr_ubpalslab_e.tga'; blue = 34.6; yellow = 10.0 },
  @{ n = 'ukr_utslab03.tga';    blue = 34.9; yellow = 9.7  },
  @{ n = 'ukr_utslab03_d.tga';  blue = 34.6; yellow = 10.0 },
  @{ n = 'ukr_utslab03_e.tga';  blue = 34.6; yellow = 8.5  },
  @{ n = 'ukr_utdoor.tga';      blue = 0.0;  yellow = 32.8 },
  @{ n = 'ukr_utconcroof.tga';  blue = 27.1; yellow = 9.1  },
  @{ n = 'ukr_utconcroof_d.tga';blue = 29.0; yellow = 7.8  },
  @{ n = 'ukr_utconcroof_e.tga';blue = 28.5; yellow = 7.7  },
  @{ n = 'ukr_ubdome.tga';      blue = 100;  yellow = 0.0  },
  @{ n = 'ukr_ubdome_d.tga';    blue = 100;  yellow = 0.0  },
  @{ n = 'ukr_utcolumn.tga';    blue = 70.3; yellow = 29.7 },
  @{ n = 'ukr_utcolumn_e.tga';  blue = 70.3; yellow = 29.7 },
  @{ n = 'ukr_utwoodstake.tga'; blue = 31.3; yellow = 68.7 },
  @{ n = 'ukr_utlilwall_d.tga'; blue = 59.4; yellow = 18.8 },
  @{ n = 'ukr_utlilwall_f.tga'; blue = 58.5; yellow = 18.5 },
  @{ n = 'ukr_utgrill.tga';     blue = 19.1; yellow = 23.4 },
  @{ n = 'ukr_ntmetalbits01.tga'; blue = 94.9; yellow = 0.0 },
  @{ n = 'ukr_ntmetalbits02.tga'; blue = 83.1; yellow = 11.9 },
  @{ n = 'ukr_housecolor2.tga'; blue = 50.0; yellow = 50.0 },
  @{ n = 'ukr_utcloth.tga';     blue = 70.3; yellow = 29.7 },
  @{ n = 'ukr_utcloth2_d.tga';  blue = 70.3; yellow = 29.7 },
  @{ n = 'ukr_utcloth2_e.tga';  blue = 70.3; yellow = 29.7 },
  @{ n = 'ukr_utcrate.tga';     blue = 17.9; yellow = 82.1 },
  @{ n = 'ukr_utcrate_r.tga';   blue = 82.1; yellow = 17.9 },
  @{ n = 'ukr_pmsandbags2.tga'; blue = 44.3; yellow = 2.6  },
  @{ n = 'ukr_pmsandbags2_d.tga'; blue = 44.3; yellow = 2.6 },
  # ---- barracks batch (2026-11-26, measured with this same classifier; cross-checked vs manifest.txt) ----
  @{ n = 'ukr_ubbarsslab.tga';      blue = 31.5; yellow = 10.0 },
  @{ n = 'ukr_utslab.tga';          blue = 0.0;  yellow = 1.6  },
  @{ n = 'ukr_utcloth2.tga';        blue = 0.0;  yellow = 0.0  },
  @{ n = 'ukr_utdrkwall.tga';       blue = 0.0;  yellow = 0.0  },
  @{ n = 'ukr_utgold.tga';          blue = 27.2; yellow = 72.8 },
  @{ n = 'ukr_utmetroof.tga';       blue = 7.8;  yellow = 7.0  },
  @{ n = 'ukr_utredmetal.tga';      blue = 92.2; yellow = 7.8  },
  @{ n = 'ukr_cbmowell01.tga';      blue = 27.4; yellow = 0.0  },
  @{ n = 'ukr_lakedusk.tga';        blue = 0.0;  yellow = 0.0  },
  @{ n = 'ukr_housecolor_khan_d.tga'; blue = 17.5; yellow = 0.0 },
  @{ n = 'ukr_wirey.tga';           blue = 0.0;  yellow = 0.0  },
  @{ n = 'ukr_wirey1.tga';          blue = 0.0;  yellow = 0.0  },
  @{ n = 'ukr_wirey2.tga';          blue = 0.0;  yellow = 0.0  },
  @{ n = 'ukr_aametalwall_e.tga';   blue = 0.0;  yellow = 0.0  },
  @{ n = 'ukr_utcloth_e.tga';       blue = 0.0;  yellow = 0.0  },
  @{ n = 'ukr_utconcroof_ds.tga';   blue = 0.0;  yellow = 0.0  },
  @{ n = 'ukr_utdrkwall_ds.tga';    blue = 0.0;  yellow = 0.0  },
  @{ n = 'ukr_utlilwall_es.tga';    blue = 0.0;  yellow = 0.0  },
  @{ n = 'ukr_utmetroof_ds.tga';    blue = 0.0;  yellow = 0.0  },
  @{ n = 'ukr_utwallg_rs.tga';      blue = 4.1;  yellow = 0.0  }
)
$fail = 0
foreach ($s in $specs) {
  $p = Join-Path $dir $s.n
  if (-not (Test-Path $p)) { "  {0} MISSING" -f $s.n; $fail++; continue }
  $r = ReadTga $p
  $tot = $r.Px.Count
  $blue = 0; $yellow = 0
  foreach ($px in $r.Px) {
    $a = ($px -shr 24) -band 0xFF
    if ($a -lt 16) { continue }
    $rr = ($px -shr 16) -band 0xFF
    $gg = ($px -shr 8) -band 0xFF
    $bb = $px -band 0xFF
    if (($bb -ge $rr) -and ($bb -ge $gg) -and (($bb - [Math]::Max($rr, $gg)) -ge 20)) { $blue++ }
    elseif (($rr -ge $gg) -and ($rr -ge $bb) -and (($rr - $bb) -ge 40) -and ($bb -le (0.4 * $gg))) { $yellow++ }
  }
  $bp = $blue * 100.0 / $tot
  $yp = $yellow * 100.0 / $tot
  $db = [Math]::Abs($bp - $s.blue)
  $dy = [Math]::Abs($yp - $s.yellow)
  $swapped = ($db -gt 4.0) -and ([Math]::Abs($bp - $s.yellow) -le 4.0) -and ([Math]::Abs($yp - $s.blue) -le 4.0)
  $ok = if (($db -le 4.0) -and ($dy -le 4.0)) { 'PASS' } elseif ($swapped) { 'SWAPPED' } else { 'FAIL' }
  if ($ok -ne 'PASS') { $fail++ }
  "  {0,-26} blue={1,5:0.00}% yellow={2,5:0.00}% (exp {3,5:0.00}/{4,5:0.00})  {5}" -f $s.n, $bp, $yp, $s.blue, $s.yellow, $ok
}
"audit done: $fail problem files"
