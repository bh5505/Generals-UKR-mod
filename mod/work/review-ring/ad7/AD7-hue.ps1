# AD7-hue.ps1 -- the SHARED pixel classifier. Dot-source this; never re-implement it inline,
# or two measurements disagree (a first pass labelled tan #AE8F5D as "flag yellow", which
# inflated the flag and hid the GLA palette).
#
# Buckets, in priority order:
#   FLAG-BLUE  #0057B7 family: blue dominates and is actually blue
#   FLAG-GOLD  #FFD700 family: very bright warm, almost no blue
#   SAND       GLA desert palette: warm, blue-deficient, r >= g-12  (tan/khaki/olive-drab)
#   GREY       saturation < 0.18 (photo, chrome, desaturated render)
#   OTHER      everything else
function Get-HueBucket([int]$r, [int]$g, [int]$b) {
    $mx = [Math]::Max($r, [Math]::Max($g, $b))
    $mn = [Math]::Min($r, [Math]::Min($g, $b))
    $sat = if ($mx -eq 0) { 0.0 } else { ($mx - $mn) / [double]$mx }
    if ($b -gt ($r + 12) -and $b -gt ($g + 8) -and $b -gt 90) { return 'FLAG-BLUE' }
    if ($r -gt 200 -and $g -gt 160 -and $b -lt 70) { return 'FLAG-GOLD' }
    if ($b -lt ($g - 10) -and $r -ge ($g - 12) -and $mx -gt 40) { return 'SAND' }
    if ($sat -lt 0.18) { return 'GREY' }
    return 'OTHER'
}
