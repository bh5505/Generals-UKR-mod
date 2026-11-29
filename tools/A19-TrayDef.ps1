# A19-TrayDef.ps1 - dump the exact MappedImage definition blocks for the tray images.
$ErrorActionPreference = 'Stop'
$files = @('SAControlBar512.INI','SUControlBar512.INI')
$want = @('SATray','SATraySmall','SUTraySmall')
foreach ($f in $files) {
  $lines = [System.IO.File]::ReadAllLines(('C:\Users\libby\Default Project\mod\work\inizzh\Data\INI\MappedImages\TextureSize_512\' + $f))
  for ($i = 0; $i -lt $lines.Count; $i++) {
    $nm = ''
    if ($lines[$i] -match '^MappedImage\s+(\S+)') { $nm = $Matches[1] }
    if ($want -notcontains $nm) { continue }
    Write-Host ('--- ' + $f + ' :: ' + $nm)
    $j = $i
    while ($j -lt $lines.Count -and $lines[$j] -notmatch '^End') { Write-Host ('  ' + $lines[$j].Trim()); $j++ }
    Write-Host '  End'
    $i = $j
  }
}
