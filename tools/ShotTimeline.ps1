# ShotTimeline.ps1 - launch the mod and capture a screenshot every N seconds into a folder,
# so a short-lived in-match window can be found instead of guessed.
param(
  [string]$Map = 'Maps\AllBuildingsAllSidesUnitTest_Save\AllBuildingsAllSidesUnitTest_Save.map',
  [string]$ModName = 'UkraineMod',
  [int]$EverySec = 4,
  [int]$TotalSec = 60,
  [string]$Tag = 'tl'
)
$ErrorActionPreference = 'Continue'
$g = 'C:\Program Files\EA Games\Command and Conquer Generals Zero Hour\Command and Conquer Generals Zero Hour'
$w = 'C:\Users\libby\Default Project'
$out = Join-Path $w ('mod\work\shots\' + $Tag)
New-Item -ItemType Directory -Force $out | Out-Null

Get-Process Generals -ErrorAction SilentlyContinue | Stop-Process -Force -ErrorAction SilentlyContinue
Start-Sleep -Seconds 3

$a = @('-quickstart', '-mod', $ModName, '-map', $Map, '-noaudio', '-novideo', '-noshellmap')
$p = Start-Process -FilePath (Join-Path $g 'Generals.exe') -ArgumentList $a -WorkingDirectory $g -PassThru
"pid=$($p.Id)"

Add-Type -AssemblyName System.Windows.Forms, System.Drawing
# park once the window exists
$parked = $false
$t0 = Get-Date
$i = 0
while (((Get-Date) - $t0).TotalSeconds -lt $TotalSec) {
  $q = Get-Process Generals -ErrorAction SilentlyContinue | Where-Object { $_.MainWindowHandle -ne 0 } | Select-Object -First 1
  if (-not $q) { Start-Sleep -Seconds 1; continue }
  if (-not $parked) {
    & powershell -NoProfile -ExecutionPolicy Bypass -File (Join-Path $w 'tools\G2.ps1') -Park -Wait 300 -Shot ('{0}-00.png' -f $Tag) | Out-Null
    $parked = $true
    'parked'
  }
  $b = [System.Windows.Forms.Screen]::PrimaryScreen.Bounds
  $bmp = New-Object System.Drawing.Bitmap($b.Width, $b.Height)
  $gfx = [System.Drawing.Graphics]::FromImage($bmp)
  $gfx.CopyFromScreen($b.X, $b.Y, 0, 0, $bmp.Size)
  $gfx.Dispose()
  $name = '{0}-{1:00}.png' -f $Tag, $i
  $bmp.Save((Join-Path $out $name), [System.Drawing.Imaging.ImageFormat]::Png)
  $bmp.Dispose()
  "t={0:0}s  {1}" -f ((Get-Date) - $t0).TotalSeconds, $name
  $i++
  Start-Sleep -Seconds $EverySec
  if (-not (Get-Process Generals -ErrorAction SilentlyContinue)) { 'process gone at t=' + [int]((Get-Date)-$t0).TotalSeconds + 's'; break }
}
Get-Process Generals -ErrorAction SilentlyContinue | Stop-Process -Force -ErrorAction SilentlyContinue
'done'
