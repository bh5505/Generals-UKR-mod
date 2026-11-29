# A12-BuildBarMap.ps1 - list the worker CommandSet in bar order with each command's ButtonImage,
# so a measured grey cell can be attributed to a specific command instead of guessed.
param(
  [string]$CommandSet = 'Ukr_GLAWorkerCommandSet',
  [string]$SetFile = 'mod\uk\Data\INI\CommandSet\UkraineCommandSet.ini',
  [string]$ButtonGlobs = 'mod\uk\Data\INI\CommandButton\*.ini',
  [string]$MappedFile = 'mod\uk\Data\INI\MappedImages\HandCreated\UkraineMappedImages.INI'
)
$ErrorActionPreference = 'Stop'

# 1) read the command set
$slots = @{}
$inSet = $false
foreach ($ln in (Get-Content $SetFile)) {
  if ($ln -match "^\s*CommandSet\s+$([regex]::Escape($CommandSet))\s*$") { $inSet = $true; continue }
  if ($inSet) {
    if ($ln -match '^\s*End\s*$') { break }
    if ($ln -match '^\s*(\d+)\s*=\s*(\S+)') { $slots[[int]$Matches[1]] = $Matches[2] }
  }
}
"commandset $CommandSet : $($slots.Count) commands"

# 2) ButtonImage per command
$btnImage = @{}
$curBtn = ''
foreach ($f in (Get-ChildItem $ButtonGlobs)) {
  foreach ($ln in (Get-Content $f.FullName)) {
    if ($ln -match '^\s*CommandButton\s+(\S+)') { $curBtn = $Matches[1]; continue }
    if ($ln -match '^\s*ButtonImage\s*=\s*(\S+)' -and $curBtn) { $btnImage[$curBtn] = $Matches[1]; $curBtn = '' }
  }
}

# 3) mapped-image coords
$coords = @{}
$curImg = ''
foreach ($ln in (Get-Content $MappedFile)) {
  if ($ln -match '^\s*MappedImage\s+(\S+)') { $curImg = $Matches[1]; continue }
  if ($ln -match '^\s*Coords\s*=\s*(.+)' -and $curImg) { $coords[$curImg] = $Matches[1].Trim(); $curImg = '' }
}

"slot  command                                  ButtonImage        coords"
foreach ($k in ($slots.Keys | Sort-Object)) {
  $cmd = $slots[$k]
  $img = $btnImage[$cmd]
  $co = if ($img -and $coords.ContainsKey($img)) { $coords[$img] } else { '' }
  $flag = ''
  if (-not $img) { $flag = '  <== NO COMMANDBUTTON' }
  elseif (-not $co) { $flag = '  <== no MappedImage (retail fallback)' }
  "{0,4}  {1,-40} {2,-17} {3}{4}" -f $k, $cmd, $img, $co, $flag
}
