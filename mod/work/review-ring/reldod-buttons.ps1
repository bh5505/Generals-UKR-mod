# reldod-buttons.ps1 - map each faction object to its CommandButtons and their text labels.
# READ-ONLY.
$ErrorActionPreference = 'Stop'
$w = 'C:\Users\libby\Default Project'
$Ukr = Join-Path $w 'mod\uk'
$files = @(Get-ChildItem (Join-Path $Ukr 'Data\INI\CommandButton') -Filter '*.ini')

$buttons = New-Object System.Collections.Generic.List[object]
foreach ($f in $files) {
  $lines = Get-Content $f.FullName
  $cur = $null
  foreach ($ln in $lines) {
    if ($ln -match '^\s*CommandButton\s+(\S+)') {
      if ($cur) { [void]$buttons.Add($cur) }
      $cur = [pscustomobject]@{ Name = $Matches[1]; File = $f.Name; Object = ''; TextLabel = ''; DescriptLabel = ''; Command = ''; ButtonImage = '' }
      continue
    }
    if (-not $cur) { continue }
    if ($ln -match '^\s*Object\s*=\s*(\S+)') { $cur.Object = $Matches[1]; continue }
    if ($ln -match '^\s*TextLabel\s*=\s*(\S+)') { $cur.TextLabel = $Matches[1]; continue }
    if ($ln -match '^\s*DescriptLabel\s*=\s*(\S+)') { $cur.DescriptLabel = $Matches[1]; continue }
    if ($ln -match '^\s*Command\s*=\s*(\S+)') { $cur.Command = $Matches[1]; continue }
    if ($ln -match '^\s*ButtonImage\s*=\s*(\S+)') { $cur.ButtonImage = $Matches[1]; continue }
  }
  if ($cur) { [void]$buttons.Add($cur); $cur = $null }
}
$buttons | Export-Csv -Path (Join-Path $w 'mod\work\review-ring\reldod-buttons.csv') -NoTypeInformation -Encoding UTF8
"buttons: $($buttons.Count)"
"  with Object= : $(@($buttons | Where-Object Object).Count)"
"  TextLabel    : $(@($buttons | Where-Object TextLabel).Count)"
"  DescriptLabel: $(@($buttons | Where-Object DescriptLabel).Count)"
"  ButtonImage  : $(@($buttons | Where-Object ButtonImage).Count)"
