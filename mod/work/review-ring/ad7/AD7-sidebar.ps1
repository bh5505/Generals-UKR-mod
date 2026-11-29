# AD7-sidebar.ps1 -- THE HEADLINE: aggregate the hue census over the buttons a player actually
# sees, deduplicated to one canonical general and weighted by how often each row is on screen.
param([string]$Root = 'C:\Users\libby\Default Project')
$ErrorActionPreference = 'Stop'
. (Join-Path $Root 'tools\DdsOps.ps1')
. (Join-Path $Root 'mod\work\review-ring\ad7\AD7-hue.ps1')
$texDir = Join-Path $Root 'mod\uk\Art\Textures'
$dir = Join-Path $Root 'mod\work\review-ring\ad7'

$row = Import-Csv (Join-Path $dir 'AD7-row.csv')
$ini = Join-Path $Root 'mod\uk\Data\INI\MappedImages\HandCreated\UkraineMappedImages.INI'
$rects = @{}
$cur = $null
foreach ($ln in [System.IO.File]::ReadAllLines($ini)) {
    if ($ln -match '^\s*MappedImage\s+(\S+)') { $cur = $matches[1]; $rects[$cur] = @{ Tex = ''; L = 0; T = 0; R = 0; B = 0 }; continue }
    if ($cur) {
        if ($ln -match '^\s*Texture\s*=\s*(\S+)') { $rects[$cur].Tex = $matches[1] }
        if ($ln -match '^\s*Coords\s*=\s*Left:(-?\d+)\s+Top:(-?\d+)\s+Right:(-?\d+)\s+Bottom:(-?\d+)') {
            $rects[$cur].L = [int]$matches[1]; $rects[$cur].T = [int]$matches[2]
            $rects[$cur].R = [int]$matches[3]; $rects[$cur].B = [int]$matches[4]
        }
        if ($ln -match '^\s*End\s*$') { $cur = $null }
    }
}

# canonical set: drop the Hrom/Melnik clones and the non-Zel duplicate worker/CC sets
$skipSets = @(
    'Ukr_GLAWorkerCommandSet', 'Ukr_Hrom_GLAWorkerCommandSet', 'Ukr_Melnik_GLAWorkerCommandSet',
    'Ukr_GLACommandCenterCommandSet', 'Ukr_Hrom_GLACommandCenterCommandSet', 'Ukr_Melnik_GLACommandCenterCommandSet',
    'Ukr_Melnik_GLABarracksCommandSet',
    'Ukr_GLAArmsDealerCommandSet', 'Ukr_GLAArmsDealerCommandSetDelivered',
    'Ukr_Hrom_GLAArmsDealerCommandSet', 'Ukr_Hrom_GLAArmsDealerCommandSetDelivered',
    'Ukr_Hrom_GLAWorkerCommandSet'
)
$weight = @{
    'WORKER (every match, opening)' = 100; 'CC BUILD ROW (every match)' = 95
    'BARRACKS ROW (every match)' = 90; 'ARMOUR PLANT ROW (every match)' = 85
    'OFFICERS HOUSE ROW (every match)' = 80; 'SUB-BUILDING ROW (often)' = 60
    'POWER TRAY (frequently)' = 50; 'TECHNICAL ROW (often)' = 45
    'SCIENCE ROW (once per match)' = 20; 'OTHER' = 10
}

$imgCache = @{}
function ImgOf([string]$tex) {
    if ($script:imgCache.ContainsKey($tex)) { return $script:imgCache[$tex] }
    $p = Join-Path $script:texDir $tex
    if (-not (Test-Path $p)) { return $null }
    $b = [System.IO.File]::ReadAllBytes($p)
    $o = @{ Px = (ReadTga $p).Px; W = [int]$b[12] + ([int]$b[13] -shl 8); H = [int]$b[14] + ([int]$b[15] -shl 8); Top = [bool]($b[17] -band 0x20) }
    $script:imgCache[$tex] = $o
    return $o
}

# accumulate per unique image, then weight by max exposure
$perImage = @{}
foreach ($r in $row) {
    if ($r.Image -eq '') { continue }
    if ($skipSets -contains $r.CommandSet) { continue }
    $w = if ($weight.ContainsKey($r.Surface)) { $weight[$r.Surface] } else { 5 }
    if (-not $perImage.ContainsKey($r.Image)) { $perImage[$r.Image] = 0 }
    if ($w -gt $perImage[$r.Image]) { $perImage[$r.Image] = $w }
}

$acc = @{ blue = 0.0; yellow = 0.0; olive = 0.0; grey = 0.0; other = 0.0 }
$wsum = 0.0
$perImageHue = @()
foreach ($name in $perImage.Keys) {
    if (-not $rects.ContainsKey($name)) { continue }
    $rc = $rects[$name]
    if (-not $rc.Tex) { continue }
    $im = ImgOf $rc.Tex
    if ($null -eq $im) { continue }
    $x0 = $rc.L; $y0 = $rc.T; $x1 = $rc.R; $y1 = $rc.B
    if ($x1 -le 0 -and $y1 -le 0) { $x0 = 0; $y0 = 0; $x1 = $im.W; $y1 = $im.H }
    $blue = 0; $yel = 0; $oli = 0; $grey = 0; $oth = 0
    for ($yy = $y0; $yy -lt $y1; $yy++) {
        $sy = if ($im.Top) { $yy } else { $im.H - 1 - $yy }
        for ($xx = $x0; $xx -lt $x1; $xx++) {
            $v = $im.Px[$sy * $im.W + $xx]
            if ((($v -shr 24) -band 0xFF) -lt 8) { continue }
            $r2 = ($v -shr 16) -band 0xFF; $g2 = ($v -shr 8) -band 0xFF; $b2 = $v -band 0xFF
            $mx = [Math]::Max($r2, [Math]::Max($g2, $b2)); $mn = [Math]::Min($r2, [Math]::Min($g2, $b2))
            switch (Get-HueBucket $r2 $g2 $b2) {
                'FLAG-BLUE' { $blue++ }
                'FLAG-GOLD' { $yel++ }
                'SAND'      { $oli++ }
                'GREY'      { $grey++ }
                default     { $oth++ }
            }
        }
    }
    $tot = $blue + $yel + $oli + $grey + $oth
    if ($tot -eq 0) { continue }
    $wgt = [double]$perImage[$name]
    $acc.blue += $wgt * ($blue / [double]$tot)
    $acc.yellow += $wgt * ($yel / [double]$tot)
    $acc.olive += $wgt * ($oli / [double]$tot)
    $acc.grey += $wgt * ($grey / [double]$tot)
    $acc.other += $wgt * ($oth / [double]$tot)
    $wsum += $wgt
    $perImageHue += [pscustomobject]@{ Image = $name; Weight = $perImage[$name]; Blue = $blue / [double]$tot; Yellow = $yel / [double]$tot; Olive = $oli / [double]$tot; Grey = $grey / [double]$tot }
}

'=== THE SHIPPED SIDEBAR, EXPOSURE-WEIGHTED ==='
'  (one canonical general; 60 distinct images; weight = how often that row is on screen)'
'  images counted: {0}   total weight: {1:N0}' -f $perImageHue.Count, $wsum
''
'  BLUE   (Ukrainian flag blue)  {0,7:P2}' -f ($acc.blue / $wsum)
'  YELLOW (Ukrainian flag gold)  {0,7:P2}' -f ($acc.yellow / $wsum)
'  OLIVE  (GLA sand palette)     {0,7:P2}   <-- DESIGN-LAW L1/L3 forbids this' -f ($acc.olive / $wsum)
'  GREY   (desaturated / photo)  {0,7:P2}' -f ($acc.grey / $wsum)
'  OTHER                         {0,7:P2}' -f ($acc.other / $wsum)
''
'=== the images that actually put olive on screen (weight >= 60) ==='
'{0,-32} {1,6} {2,7} {3,7} {4,7}' -f 'image','weight','blue','yellow','olive'
foreach ($x in ($perImageHue | Where-Object { $_.Weight -ge 60 } | Sort-Object { -$_.Olive } | Select-Object -First 16)) {
    '{0,-32} {1,6} {2,7:P1} {3,7:P1} {4,7:P1}' -f $x.Image, $x.Weight, $x.Blue, $x.Yellow, $x.Olive
}
''
'=== and the images that DO show the flag correctly (weight >= 60) ==='
'{0,-32} {1,6} {2,7} {3,7} {4,7}' -f 'image','weight','blue','yellow','olive'
foreach ($x in ($perImageHue | Where-Object { $_.Weight -ge 60 } | Sort-Object { -($_.Blue + $_.Yellow) } | Select-Object -First 10)) {
    '{0,-32} {1,6} {2,7:P1} {3,7:P1} {4,7:P1}' -f $x.Image, $x.Weight, $x.Blue, $x.Yellow, $x.Olive
}

