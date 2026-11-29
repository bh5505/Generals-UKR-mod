$ErrorActionPreference = 'Stop'
$path = 'C:\Users\libby\Default Project\tools\ReplaceStarWithTryzub.ps1'

$txt = [System.IO.File]::ReadAllText($path)

# 1. remove the duplicate block wherever it currently sits
$blockPattern = "(?m)^# ring ellipse centre \+ radii\..*?\r?\n(?:.*\r?\n)*?Write-Output \(`"   ring ellipse:.*?\r?\n"
$txt = [System.Text.RegularExpressions.Regex]::Replace($txt, $blockPattern, '', 'Singleline')

# 2. insert the definitions immediately after $device is settled
$anchor = 'Write-Output ("   device {0}px bbox {1}x{2} at ({3},{4}) centroid ({5:N2},{6:N2})" -f $device.Px,$device.RW,$device.RH,$device.X0,$device.Y0,$device.CX,$device.CY)'
if ($txt.IndexOf($anchor) -lt 0) { throw 'anchor not found' }

$insert = @'

# ring ellipse: centre + radii. Needed EARLY (the hole capping and the radial
# reconstruction both use it). It was previously declared much later, which left
# $rxE/$ryE at 0 and divided by zero.
$cxE = ($ring.X0 + $ring.X1) / 2.0
$cyE = ($ring.Y0 + $ring.Y1) / 2.0
$rxE = $ring.RW / 2.0
$ryE = $ring.RH / 2.0
if ($rxE -le 0 -or $ryE -le 0) { throw "bad ring ellipse: rx=$rxE ry=$ryE" }
Write-Output ("   ring ellipse: centre ({0:N1},{1:N1}) rx {2:N1} ry {3:N1}" -f $cxE,$cyE,$rxE,$ryE)
'@

$txt = $txt.Replace($anchor, $anchor + $insert)

# 3. the later "ring centre ..." line is now redundant - drop it if present
$txt = [System.Text.RegularExpressions.Regex]::Replace($txt, '(?m)^Write-Output \("   ring centre \(\{[0-9]+,?.*?ry \{3:N1\}; wreath protected.*?\)\r?\n', '')

[System.IO.File]::WriteAllText($path, $txt, (New-Object System.Text.UTF8Encoding($false)))
Write-Output "patched"
Select-String -Path $path -Pattern '\$cxE\s*=|\$rxE\s*=|\$ryE\s*=|ring ellipse' | ForEach-Object { "$($_.LineNumber): $($_.Line.Trim())" }
