# A19-WndRects.ps1 - dump NAME + SCREENRECT for every window in a text .wnd file.
param(
  [Parameter(Mandatory=$true)][string]$Path,
  [string]$Filter = ''
)
$ErrorActionPreference = 'Stop'
$lines = Get-Content $Path
$name = $null
foreach ($ln in $lines) {
  if ($ln -match 'NAME = "([^"]+)"') { $name = $Matches[1] }
  elseif ($ln -match 'UPPERLEFT:\s*(-?\d+)\s+(-?\d+)') {
    $x0 = [int]$Matches[1]; $y0 = [int]$Matches[2]
    if ($ln -match 'BOTTOMRIGHT:\s*(-?\d+)\s+(-?\d+)') {
      $x1 = [int]$Matches[2-2+0+0]; $y1 = [int]$Matches[2]
    }
  }
  elseif ($ln -match 'BOTTOMRIGHT:\s*(-?\d+)\s+(-?\d+)' -and $name) {
    if (-not $Filter -or $name -match $Filter) {
      '{0,-46} ({1},{2})..({3},{4})  {5}x{6}' -f $name, $script:x0, $y0, $Matches[1], $Matches[2], ([int]$Matches[1]-$x0), ([int]$Matches[2]-$y0)
    }
    $name = $null
  }
}
