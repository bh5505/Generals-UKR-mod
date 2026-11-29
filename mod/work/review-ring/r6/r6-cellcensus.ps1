# r6-cellcensus.ps1 - measure every shipped render cell (120 and 60) for luminance/contrast.
param([string]$CellsDir = 'mod\work\ui\render\cells', [int]$Size = 120)
$ErrorActionPreference='Stop'
$here = Split-Path -Parent $MyInvocation.MyCommand.Path
if (-not ('R6Img.Img' -as [type])) {
  Add-Type -TypeDefinition ([IO.File]::ReadAllText((Join-Path $here 'R6Img.cs'))) -ReferencedAssemblies @('System','System.Core','System.Drawing') -Language CSharp
}
$rows = @()
foreach ($f in (Get-ChildItem $CellsDir -Filter ('*_' + $Size + '.tga'))) {
  $im = [R6Img.Img]::Load($f.FullName)
  $n = $im.W * $im.H
  $s = 0.0; $mn = 255.0; $mx = 0.0
  $h = New-Object int[] 256
  for ($i = 0; $i -lt $n; $i++) { $l = $im.Lum($i); $s += $l; if ($l -lt $mn) { $mn = $l }; if ($l -gt $mx) { $mx = $l }; $h[[int][Math]::Round($l)]++ }
  $cum = 0; $p5 = 0; $p95 = 0
  for ($v = 0; $v -lt 256; $v++) { $cum += $h[$v]; if ($p5 -eq 0 -and $cum -ge ($n*0.05)) { $p5 = $v }; if ($p95 -eq 0 -and $cum -ge ($n*0.95)) { $p95 = $v } }
  $rows += [pscustomobject]@{ Id = ($f.BaseName -replace ('_' + $Size + '$'), ''); Mean = [Math]::Round(($s/$n), 1); Min = [int]$mn; Max = [int]$mx; P5 = $p5; P95 = $p95 }
}
Write-Host ("=== {0} cells at {1}x{2}" -f $rows.Count, $Size, [int]($Size*0.8))
$rows | Sort-Object Mean | Format-Table -AutoSize | Out-String -Width 90 | Write-Host
$means = $rows | ForEach-Object { $_.Mean }
$st = $means | Measure-Object -Average -Minimum -Maximum
Write-Host ("MEAN LUMINANCE: avg {0:N1}  min {1}  max {2}  range {3}" -f $st.Average, $st.Minimum, $st.Maximum, ($st.Maximum-$st.Minimum))
Write-Host ("cells below 90: {0} of {1}" -f (($rows | Where-Object { $_.Mean -lt 90 }).Count), $rows.Count)
