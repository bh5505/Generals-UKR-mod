# r6-view.ps1 - render numeric/ASCII views of any image. ASCII only.
param(
  [Parameter(Mandatory=$true)][string]$Path,
  [int]$Rows = 24,
  [int]$Cols = 60,
  [double]$BgTol = 30,
  [switch]$NoAscii
)
$ErrorActionPreference='Stop'
$here = Split-Path -Parent $MyInvocation.MyCommand.Path
if (-not ('R6Img.Img' -as [type])) {
  Add-Type -TypeDefinition ([IO.File]::ReadAllText((Join-Path $here 'R6Img.cs'))) -ReferencedAssemblies @('System','System.Core','System.Drawing') -Language CSharp
}
$im = [R6Img.Img]::Load((Resolve-Path $Path).Path)
Write-Host ($im.Stats([IO.Path]::GetFileName($Path)))
$subj = [R6Img.Sil]::BackgroundFill($im, $BgTol)
$big = [R6Img.Sil]::Largest($im, $subj)
$nc = [R6Img.Sil]::Count($big)
$all = [R6Img.Sil]::Count($subj)
Write-Host ("SILVERSE light: subject {0} px ({1:F4} of {2})  largest blob {3} px ({4:F4})" -f $all, ($all/[double]($im.W*$im.H)), ($im.W*$im.H), $nc, ($nc/[double]($im.W*$im.H)))
if (-not $NoAscii) {
  Write-Host "--- luminance ---"
  Write-Host ($im.AsciiMap($Rows, $Cols))
  Write-Host "--- silhouette (largest blob) ---"
  Write-Host ([R6Img.Sil]::MaskAscii($big, $im.W, $im.H, $Rows, $Cols))
}
