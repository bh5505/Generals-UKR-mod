# A12-Scale.ps1 - produce ONE small scaled copy of a capture for human/agent inspection.
# Budget rule: never read a full-resolution capture (5 MB PNG). 480 px wide is ~60-120 KB.
param(
  [Parameter(Mandatory=$true)][string]$Path,
  [int]$Width = 480,
  [string]$Out = ''
)
$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.Drawing
$img = [System.Drawing.Bitmap]::FromFile($Path)
$h = [int]($img.Height * ($Width / [double]$img.Width))
$dst = New-Object System.Drawing.Bitmap($Width, $h)
$g = [System.Drawing.Graphics]::FromImage($dst)
$g.InterpolationMode = [System.Drawing.Drawing2D.InterpolationMode]::HighQualityBicubic
$g.DrawImage($img, 0, 0, $Width, $h)
$g.Dispose(); $img.Dispose()
if (-not $Out) {
  $Out = Join-Path (Join-Path 'C:\Users\libby\Default Project' 'mod\work\qa\scaled') ((Split-Path $Path -Leaf) -replace '\.png$', "-$Width.png")
}
New-Item -ItemType Directory -Force (Split-Path $Out -Parent) | Out-Null
$dst.Save($Out, [System.Drawing.Imaging.ImageFormat]::Png)
$dst.Dispose()
"scaled -> $Out  ($([Math]::Round((Get-Item $Out).Length/1KB,0)) KB)"
