param(
  [Parameter(Mandatory=$true)][string]$Blocks,
  [string]$Label = ''
)
$ErrorActionPreference = 'Stop'
$w = (Get-Location).Path
$src = 'mod\uk'
$tree = Join-Path $w 'mod\work\bisect\tree'
$blkDir = Join-Path $w 'mod\work\bisect\blocks'
$install = 'C:\Users\libby\OneDrive\Documents\Command and Conquer Generals Zero Hour Data\UkraineMod'
$dist = Join-Path $w 'mod\dist'

# expand spec like "1-30" or "5,7,9-12"
$sel = @()
foreach ($part in ($Blocks -split ',')) {
  $part = $part.Trim()
  if ($part -match '^(\d+)-(\d+)$') {
    for ($i = [int]$Matches[1]; $i -le [int]$Matches[2]; $i++) { $sel += $i }
  } elseif ($part -match '^\d+$') {
    $sel += [int]$part
  } else { throw "bad block spec: $part" }
}
$sel = $sel | Sort-Object -Unique

# build candidate object file
$outLines = @('; bisect candidate: blocks ' + ($sel -join ','))
foreach ($i in $sel) {
  $f = Get-ChildItem $blkDir -Filter ("blk{0:D3}_*.ini" -f $i) | Select-Object -First 1
  if (-not $f) { throw "block $i not found" }
  $outLines += (Get-Content $f.FullName)
  $outLines += ''
}
$objPath = Join-Path $tree 'Data\INI\Object\UkraineFaction.ini'
if (Test-Path $tree) { Remove-Item $tree -Recurse -Force }
robocopy (Join-Path $w $src) $tree /MIR /NFL /NDL /NJH /NJS /NP | Out-Null
if ($LASTEXITCODE -ge 8) { throw "robocopy failed: $LASTEXITCODE" }
New-Item -ItemType Directory -Path (Split-Path $objPath -Parent) -Force | Out-Null
$outLines | Set-Content $objPath -Encoding ASCII

# pack
if (-not (Test-Path $dist)) { New-Item -ItemType Directory -Path $dist | Out-Null }
$big = Join-Path $dist 'bisect.big'
if (Test-Path $big) { Remove-Item $big -Force }
& powershell -NoProfile -ExecutionPolicy Bypass -File (Join-Path $w 'tools\BigPack.ps1') -OutPath $big -OverlayDir $tree | Out-Null
if (-not (Test-Path $big)) { throw "pack failed" }
$size = (Get-Item $big).Length

# install (force OneDrive hydration + verify)
$installed = Join-Path $install 'UkraineMod.big'
Copy-Item $big $installed -Force
$bytes = [System.IO.File]::ReadAllBytes($installed)
if ($bytes.Count -ne (Get-Item $big).Length) { throw "install size mismatch: $($bytes.Count)" }

# test
$res = & powershell -NoProfile -ExecutionPolicy Bypass -File (Join-Path $w 'tools\HeadlessCrashTest.ps1')
Write-Output ("BISECT [{0}] count={1} big={2:N0}:" -f $Label, $sel.Count, $size)
$res | ForEach-Object { Write-Output "  $_" }
