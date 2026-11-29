# A19-BatchCrop.ps1 - run A19-CropToClass for every row of a crop plan TSV.
# Plan columns: id, src, cx, cy, size (client px), optional heal.
param([string]$Plan = 'mod\work\capture\cropplan.tsv')
$ErrorActionPreference = 'Continue'
$w = 'C:\Users\libby\Default Project'
$lines = [System.IO.File]::ReadAllLines((Join-Path $w $Plan))
$hdr = $lines[0] -split "`t"
for ($i = 1; $i -lt $lines.Count; $i++) {
  $c = $lines[$i] -split "`t"
  if ($c.Count -lt 5) { continue }
  $v = @{}
  for ($k = 0; $k -lt $hdr.Count -and $k -lt $c.Count; $k++) { $v[$hdr[$k]] = $c[$k] }
  if ($v['done'] -eq 'y') { Write-Host ('skip ' + $v['id']); continue }
  $args = @('-Src', $v['src'], '-Name', $v['id'], '-Cx', $v['cx'], '-Cy', $v['cy'], '-Size', $v['size'])
  if ($v['heal']) { $args += @('-Heal', $v['heal']) }
  Write-Host ('--- crop ' + $v['id'])
  & powershell -NoProfile -ExecutionPolicy Bypass -File (Join-Path $w 'tools\A19-CropToClass.ps1') @args
}
