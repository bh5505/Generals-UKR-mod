# Get-EngineFn.ps1 - print the body of an engine function by name.
param(
  [Parameter(Mandatory=$true)][string]$File,
  [Parameter(Mandatory=$true)][string]$Pattern,
  [int]$Lines = 40
)
$src = 'C:\Users\libby\AppData\Local\Temp\opencode\ggc'
$p = Get-ChildItem $src -Recurse -Filter $File -ErrorAction SilentlyContinue | Select-Object -First 1
if (-not $p) { '   FILE NOT FOUND: ' + $File; exit 1 }
$l = [System.IO.File]::ReadAllLines($p.FullName)
for ($i = 0; $i -lt $l.Count; $i++) {
  if ($l[$i] -match $Pattern) {
    '--- ' + $p.FullName.Replace($src+'\','') + '  match at L' + ($i+1) + ' ---'
    for ($j = $i; $j -lt [Math]::Min($i + $Lines, $l.Count); $j++) { 'L' + ($j+1) + ': ' + $l[$j] }
    ''
  }
}
