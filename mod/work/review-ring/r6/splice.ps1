$p='tools\W3DRenderAudit.ps1'
$lines = [IO.File]::ReadAllLines((Resolve-Path $p).Path)
$new = [IO.File]::ReadAllLines((Resolve-Path 'mod\work\review-ring\r6\contactsheet.ps1').Path)
# replace lines 277..313 (1-based) i.e. indexes 276..312
$head = $lines[0..275]
$tail = $lines[313..($lines.Count-1)]
$out = @()
$out += $head
$out += $new
$out += $tail
[IO.File]::WriteAllLines((Resolve-Path $p).Path, $out)
Write-Host ("rewrote: " + $out.Count + " lines")
