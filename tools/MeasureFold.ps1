# MeasureFold.ps1 - print QA-classifier blue%/yellow% for named TGAs (no verdict)
param([Parameter(Mandatory=$true)][string]$Dir)
$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot 'DdsOps.ps1')
$names = @('ukr_aametalwall_e.tga','ukr_cbmowell01.tga','ukr_housecolor_khan_d.tga','ukr_lakedusk.tga','ukr_ubbarsslab.tga','ukr_utcloth_e.tga','ukr_utcloth2.tga','ukr_utconcroof_ds.tga','ukr_utdrkwall.tga','ukr_utdrkwall_ds.tga','ukr_utgold.tga','ukr_utlilwall_es.tga','ukr_utmetroof.tga','ukr_utmetroof_ds.tga','ukr_utredmetal.tga','ukr_utslab.tga','ukr_utwallg_rs.tga','ukr_wirey.tga','ukr_wirey1.tga','ukr_wirey2.tga')
foreach ($n in $names) {
  $p = Join-Path $Dir $n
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
  '{0,-26} blue={1,5:0.00}%  yellow={2,5:0.00}%' -f $n, $bp, $yp
}
