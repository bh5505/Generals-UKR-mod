# QaFold.ps1 - verify shipped fold-in TGAs against artist manifest values (palette % + probe pixels)
$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot 'DdsOps.ps1')
$dir = 'C:\Users\libby\Default Project\mod\uk\Art\Textures'

# name | blue% | yellow% | note
$specs = @(
  @{ n = 'ukr_utwall_d.tga';      blue = 33.5; yellow = 9.7  },
  @{ n = 'ukr_utcloth.tga';       blue = 70.3; yellow = 29.7 },
  @{ n = 'ukr_utslab03.tga';      blue = 34.9; yellow = 9.7  },
  @{ n = 'ukr_utlilwall_d.tga';   blue = 59.4; yellow = 18.8 },
  @{ n = 'ukr_pmsandbags2.tga';   blue = 44.3; yellow = 2.6  },
  @{ n = 'ukr_utcrate.tga';       blue = 17.9; yellow = 82.1 },
  @{ n = 'ukr_utcrate_r.tga';     blue = 82.1; yellow = 17.9 },
  @{ n = 'ukr_utdoor.tga';        blue = 0.0;  yellow = 32.8 },
  @{ n = 'ukr_ubdome.tga';        blue = 100;  yellow = 0.0  }
)
foreach ($s in $specs) {
  $r = ReadTga (Join-Path $dir $s.n)
  $tot = $r.Px.Count
  $blue = 0; $yellow = 0; $trans = 0
  foreach ($p in $r.Px) {
    $a = ($p -shr 24) -band 0xFF
    if ($a -lt 16) { $trans++; continue }
    $rr = ($p -shr 16) -band 0xFF
    $gg = ($p -shr 8) -band 0xFF
    $bb = $p -band 0xFF
    if (($bb -ge $rr) -and ($bb -ge $gg) -and (($bb - [Math]::Max($rr, $gg)) -ge 20)) { $blue++ }
    elseif (($rr -ge $gg) -and ($rr -ge $bb) -and (($rr - $bb) -ge 40) -and ($bb -le 0.4 * $gg)) { $yellow++ }
  }
  $bp = ($blue * 100.0 / $tot)
  $yp = ($yellow * 100.0 / $tot)
  $db = [Math]::Abs($bp - $s.blue)
  $dy = [Math]::Abs($yp - $s.yellow)
  $ok = if (($db -le 4.0) -and ($dy -le 4.0)) { 'PASS' } else { 'FAIL' }
  "  {0,-24} {1,4}x{2,-4} blue={3,5:0.00}% (exp {4,5:0.00}) yellow={5,5:0.00}% (exp {6,5:0.00}) trans={7,5:0.00}%  {8}" -f $s.n, $r.W, $r.H, $bp, $s.blue, $yp, $s.yellow, ($trans * 100.0 / $tot), $ok
}
# roundel probes (64x64): center yellow opaque, corners transparent
$r = ReadTga (Join-Path $dir 'ukr_gstlth.tga')
$c = $r.Px[($r.W / 2) * $r.W + ($r.H / 2)]
"  ukr_gstlth.tga  {0,4}x{1,-4} center=0x{2:X8} (exp FFD700 a255)  tl=0x{3:X8} (exp a0)" -f $r.W, $r.H, $c, $r.Px[0]
"  ukr_zhca_gstlth.tga: "
$r2 = ReadTga (Join-Path $dir 'ukr_zhca_gstlth.tga')
$c2 = $r2.Px[($r2.W / 2) * $r2.W + ($r2.H / 2)]
"  {0,4}x{1,-4} center=0x{2:X8}  tl=0x{3:X8}" -f $r2.W, $r2.H, $c2, $r2.Px[0]
