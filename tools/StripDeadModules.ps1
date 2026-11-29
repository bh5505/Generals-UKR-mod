param(
  [Parameter(Mandatory=$true)][string]$Path
)
# Remove dead GLA power modules (12=BlackMarketNuke, 13=Anthrax, 21=SneakAttack)
# from the three GENERAL CC objects only (the base clone is already clean).
$targets = @('Ukr_Zel_UkraineCommandCenter','Ukr_Hrom_UkraineCommandCenter','Ukr_Melnik_UkraineCommandCenter')
$deadTags = @('ModuleTag_12','ModuleTag_13','ModuleTag_21')
$f = Get-Content $Path
$out = New-Object 'System.Collections.Generic.List[string]'
$i = 0
$removed = 0
while ($i -lt $f.Count) {
  $line = $f[$i]
  # detect start of a target object block
  if ($line -match '^Object (\w+)\s*$') {
    $objName = $Matches[1]
    if ($targets -contains $objName) {
      $inTarget = $true
      $out.Add($line)
      $i++
      # scan to block end, filtering dead modules
      while ($i -lt $f.Count) {
        if ($f[$i] -match '^\s*Behavior\s*=\s*OCLSpecialPower\s+ModuleTag_\d+') {
          $tag = ($f[$i] -replace '.*ModuleTag_(\w+)','ModuleTag_$1')
          if ($deadTags -contains $tag) {
            # skip through the closing '  End' inclusive
            $j = $i
            while ($j -lt $f.Count -and $f[$j] -notmatch '^\s{2}End\s*$') { $j++ }
            $j++ # include the End line
            $removed++
            Write-Host ("removed {0} block {1} from {2}" -f $objName, $tag, $line)
            $i = $j
            continue
          }
        }
        $out.Add($f[$i])
        $i++
        if ($f[$i-1] -match '^(End|END)\s*$') { break }
      }
      continue
    }
  }
  $out.Add($line)
  $i++
}
if ($out.Count -ne $f.Count) {
  Set-Content -Path $Path -Value $out -Encoding ASCII
  Write-Host ("total removed: {0}; lines {1} -> {2}" -f $removed, $f.Count, $out.Count)
} else {
  Write-Host "nothing removed (unexpected)"
}
