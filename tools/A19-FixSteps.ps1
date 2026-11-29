# A19-FixSteps.ps1 - rewrite steps files so every building placement click is issued twice
# (the placement click loses a race ~50% of the time; the ghost stays green when it does).
# Pattern being matched:
#   wait:700 / shot:<ghost> / click:<P>   ->   click:<P> / wait:1400 / click:<P>
$w = 'C:\Users\libby\Default Project'
$files = @('a19c-steps-V1.txt','a19c-steps-V2.txt','a19c-steps-V3.txt','a19c-steps-W1.txt','a19c-steps-P1.txt','a19c-steps-P2.txt','a19c-steps-I2.txt','a19c-steps-S1.txt','a19c-steps-S2.txt')
foreach ($f in $files) {
  $p = Join-Path $w ('mod\work\qa\' + $f)
  if (-not (Test-Path $p)) { continue }
  $lines = [System.IO.File]::ReadAllLines($p)
  $out = New-Object System.Collections.ArrayList
  for ($i = 0; $i -lt $lines.Count; $i++) {
    $l = $lines[$i]
    $isPlacement = ($i -ge 2 -and (($lines[$i-2] -match '^wait:700$' -and $lines[$i-1] -match '^shot:') -or ($lines[$i-1] -match '^wait:700$')) -and $l -match '^click:(\d+),(\d+)$')
    [void]$out.Add($l)
    if ($isPlacement) {
      [void]$out.Add('wait:1400')
      [void]$out.Add($l)
      Write-Host ($f + ': doubled placement click ' + $l)
    }
  }
  [System.IO.File]::WriteAllLines($p, $out, [System.Text.Encoding]::ASCII)
}
