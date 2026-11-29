# A12f-Wnd.ps1 - list every WINDOW in a text .wnd with its NAME and SCREENRECT, as text.
# Each WINDOW block is [WINDOWTYPE, SCREENRECT, NAME, ...]; NAME follows SCREENRECT, so this walks
# forward from every SCREENRECT to the next NAME line rather than trusting adjacency.
param(
  [Parameter(Mandatory=$true)][string]$Path,
  [string]$Filter = ''
)
$ErrorActionPreference = 'Stop'
$l = Get-Content $Path
for ($i = 0; $i -lt $l.Count; $i++) {
  if ($l[$i] -notmatch 'SCREENRECT\s*=\s*UPPERLEFT:\s*(-?\d+)\s+(-?\d+)') { continue }
  $x0 = [int]$Matches[1]; $y0 = [int]$Matches[2]
  $x1 = $null; $y1 = $null; $res = ''
  for ($j = $i; $j -lt [Math]::Min($i + 6, $l.Count); $j++) {
    if ($l[$j] -match 'BOTTOMRIGHT:\s*(-?\d+)\s+(-?\d+)') { $x1 = [int]$Matches[1]; $y1 = [int]$Matches[2] }
    if ($l[$j] -match 'CREATIONRESOLUTION:\s*(\d+)\s+(\d+)') { $res = "$($Matches[1])x$($Matches[2])" }
  }
  if ($null -eq $x1) { continue }
  $name = ''
  for ($j = $i; $j -lt [Math]::Min($i + 30, $l.Count); $j++) {
    if ($l[$j] -match 'NAME\s*=\s*"([^"]*)"') { $name = $Matches[1]; break }
    if ($j -gt $i -and $l[$j] -match 'SCREENRECT') { break }
  }
  if ($Filter -and $name -notmatch $Filter) { continue }
  $cx = [int](($x0 + $x1) / 2); $cy = [int](($y0 + $y1) / 2)
  '{0,-58} ({1,4},{2,4})..({3,4},{4,4})  {5,4}x{6,-4} centre({7,4},{8,4})  {9}' -f `
    ($name -replace '^.*wnd:', ''), $x0, $y0, $x1, $y1, ($x1 - $x0), ($y1 - $y0), $cx, $cy, $res
}
