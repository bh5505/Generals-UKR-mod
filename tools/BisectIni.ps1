# BisectIni.ps1 - find which overlay INI file makes the game fail to initialise.
#
# The game reports "Uncaught Exception during initialization" with no line number, so the only
# reliable method is differential: build an overlay containing the minimum set of INI files the
# faction needs, launch, and add files back until it breaks.
#
# This script does the mechanical part: it assembles an overlay in which the faction directory has
# exactly the requested files (everything else in Data\INI is replaced by an empty file so the
# engine never parses it), keeping all Art\ and Data\English assets.
#
# Usage:
#   BisectIni.ps1 -Tag b1 -Keep UkrainePlayerTemplate,UkraineScience,UkraineCommandSet
#   BisectIni.ps1 -Tag b2 -Keep ... -Launch        # also launch and report ALIVE/DIED
param(
  [Parameter(Mandatory=$true)][string]$Tag,
  [string[]]$Keep = @(),
  [switch]$KeepAll,
  [switch]$Launch,
  [int]$WaitSec = 18
)
$ErrorActionPreference = 'Stop'
$w = 'C:\Users\libby\Default Project'
$src = Join-Path $w 'mod\uk'
$dst = Join-Path $w ('mod\work\ccx\' + $Tag)

# Normalise -Keep: when the harness passes it as one comma-joined string, split it.
$keepList = New-Object System.Collections.Generic.List[string]
foreach ($k in $Keep) {
  foreach ($one in ($k -split ',')) {
    $t = $one.Trim()
    if ($t) { $keepList.Add($t) }
  }
}
if (Test-Path $dst) { Remove-Item $dst -Recurse -Force }
New-Item -ItemType Directory -Path $dst -Force | Out-Null

# assets + everything except INI
Copy-Item (Join-Path $src '*') $dst -Recurse -Force

$iniRoot = Join-Path $dst 'Data\INI'
$kept = @()
foreach ($f in (Get-ChildItem $iniRoot -Recurse -Filter '*.ini')) {
  $base = $f.BaseName
  if ($KeepAll) { $kept += $f.Name; continue }
  $want = $false
  foreach ($k in $keepList) { if ($base -ieq $k) { $want = $true; break } }
  if ($want) { $kept += $f.Name }
  else { [System.IO.File]::WriteAllText($f.FullName, "; emptied by BisectIni.ps1`r`n", [System.Text.Encoding]::ASCII) }
}
"kept {0} INI file(s): {1}" -f $kept.Count, ($kept -join ', ')
"overlay: $dst"

if ($Launch) {
  $g = 'C:\Program Files\EA Games\Command and Conquer Generals Zero Hour\Command and Conquer Generals Zero Hour'
  Get-Process Generals -ErrorAction SilentlyContinue | Stop-Process -Force -ErrorAction SilentlyContinue
  Start-Sleep -Seconds 2
  $p = Start-Process -FilePath (Join-Path $g 'Generals.exe') `
       -ArgumentList @('-mod', $dst, '-noaudio', '-novideo', '-nologo', '-noshellmap', '-win') `
       -WorkingDirectory $g -PassThru
  Start-Sleep -Seconds $WaitSec
  $q = Get-Process Generals -ErrorAction SilentlyContinue | Where-Object { $_.MainWindowHandle -ne 0 } | Select-Object -First 1
  if ($q) {
    'RESULT: ALIVE (window up)'
    # park + screenshot for evidence
    Add-Type -AssemblyName System.Drawing
    $bmp = New-Object System.Drawing.Bitmap 900, 700
    $gfx = [System.Drawing.Graphics]::FromImage($bmp)
    $rect = New-Object System.Drawing.Rectangle 0, 0, 900, 700
    $gfx.CopyFromScreen(0, 0, 0, 0, $bmp.Size)
    $gfx.Dispose()
    $outDir = Join-Path $w ('mod\work\shots\' + $Tag)
    New-Item -ItemType Directory -Force $outDir | Out-Null
    $bmp.Save((Join-Path $outDir 'alive.png'), [System.Drawing.Imaging.ImageFormat]::Png)
    $bmp.Dispose()
    "shot: $outDir\alive.png"
  } else {
    'RESULT: DIED'
  }
  Get-Process Generals -ErrorAction SilentlyContinue | Stop-Process -Force -ErrorAction SilentlyContinue
}
