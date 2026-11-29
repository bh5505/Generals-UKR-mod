# r6-flatcheck.ps1 - is the SUBJECT readable, or is it a black silhouette on a bright plate?
# For each cell: segment the subject (texture-energy, works on both pipelines), then report
# subject mean luminance vs background mean luminance and the ratio.
param([string]$List = '', [string]$Tag = 'set')
$ErrorActionPreference='Stop'
$here = Split-Path -Parent $MyInvocation.MyCommand.Path
if (-not ('R6Img.Img' -as [type])) {
  Add-Type -TypeDefinition ([IO.File]::ReadAllText((Join-Path $here 'R6Img.cs'))) -ReferencedAssemblies @('System','System.Core','System.Drawing') -Language CSharp
}
if (-not ('R6Tex.T' -as [type])) {
  Add-Type -TypeDefinition ([IO.File]::ReadAllText((Join-Path $here 'R6Tex.cs'))) -ReferencedAssemblies @('System','System.Core') -Language CSharp
}
$files = @()
foreach ($ln in [IO.File]::ReadLines($List)) { if ($ln.Trim()) { $files += $ln.Trim() } }
Write-Host ("=== SUBJECT vs BACKGROUND  (" + $Tag + ")")
Write-Host ("{0,-24} {1,7} {2,7} {3,7} {4,7} {5,7} {6}" -f 'FILE','subjL','subjSD','bgL','subj%','ratio','verdict')
$rows = @()
foreach ($f in $files) {
  $im = [R6Img.Img]::Load((Resolve-Path $f).Path)
  $lum = $im.LumArray()
  $m = [R6Tex.T]::Subject($lum, $im.W, $im.H, 2, 2, 1.0)
  $n = $im.W * $im.H
  $sS = 0.0; $s2 = 0.0; $cS = 0; $sB = 0.0; $cB = 0
  for ($i = 0; $i -lt $n; $i++) {
    if ($m[$i]) { $sS += $lum[$i]; $s2 += $lum[$i]*$lum[$i]; $cS++ } else { $sB += $lum[$i]; $cB++ }
  }
  $subMean = 0.0; $subSd = 0.0
  if ($cS -gt 0) { $subMean = $sS/$cS; $v = $s2/$cS - $subMean*$subMean; if ($v -gt 0) { $subSd = [Math]::Sqrt($v) } }
  $bgMean = 0.0; if ($cB -gt 0) { $bgMean = $sB/$cB }
  $ratio = 0.0; if ($bgMean -gt 0) { $ratio = $subMean/$bgMean }
  $verdict = 'ok'
  if ($ratio -lt 0.55) { $verdict = 'SUBJECT DARKER THAN PLATE' }
  if ($subSd -lt 14) { $verdict = 'FLAT SUBJECT' }
  if ($cS -lt ($n*0.08)) { $verdict = 'SEGMENT FAILED' }
  Write-Host ("{0,-24} {1,7:N1} {2,7:N1} {3,7:N1} {4,6:N1}% {5,7:N2} {6}" -f `
    [IO.Path]::GetFileName($f), $subMean, $subSd, $bgMean, (100.0*$cS/$n), $ratio, $verdict)
  $rows += [pscustomobject]@{ File = [IO.Path]::GetFileName($f); SubjL = [Math]::Round($subMean,1); SubjSD = [Math]::Round($subSd,1); BgL = [Math]::Round($bgMean,1); Ratio = [Math]::Round($ratio,2); Verdict = $verdict }
}
$rows | Export-Csv -Path (Join-Path $here ('flatcheck-' + $Tag + '.csv')) -NoTypeInformation
