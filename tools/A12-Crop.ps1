# A12-Crop.ps1 - crop a fractional region and upscale it, so a single small image can be read
# without ever loading a full-resolution PNG into an agent's context.
param(
  [Parameter(Mandatory=$true)][string]$Path,
  [double]$X0 = 0, [double]$Y0 = 0, [double]$X1 = 1, [double]$Y1 = 1,
  [int]$Zoom = 2,
  [string]$Out = ''
)
$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.Drawing
$img = [System.Drawing.Bitmap]::FromFile($Path)
$W = $img.Width; $H = $img.Height
$sx = [int]($X0 * $W); $sy = [int]($Y0 * $H)
$cw = [int](($X1 - $X0) * $W); $ch = [int](($Y1 - $Y0) * $H)
if ($cw -lt 1) { $cw = 1 }; if ($ch -lt 1) { $ch = 1 }
$dst = New-Object System.Drawing.Bitmap(($cw * $Zoom), ($ch * $Zoom))
$g = [System.Drawing.Graphics]::FromImage($dst)
$g.InterpolationMode = [System.Drawing.Drawing2D.InterpolationMode]::NearestNeighbor
$g.PixelOffsetMode = [System.Drawing.Drawing2D.PixelOffsetMode]::Half
$src = New-Object System.Drawing.Rectangle($sx, $sy, $cw, $ch)
$dr = New-Object System.Drawing.Rectangle(0, 0, ($cw * $Zoom), ($ch * $Zoom))
$g.DrawImage($img, $dr, $src, [System.Drawing.GraphicsUnit]::Pixel)
$g.Dispose(); $img.Dispose()
if (-not $Out) {
  $Out = Join-Path 'C:\Users\libby\Default Project\mod\work\qa\scaled' ((Split-Path $Path -Leaf) -replace '\.png$', '') + '-crop.png'
}
New-Item -ItemType Directory -Force (Split-Path $Out -Parent) | Out-Null
$dst.Save($Out, [System.Drawing.Imaging.ImageFormat]::Png)
$dst.Dispose()
"cropped x=$sx..$($sx+$cw) y=$sy..$($sy+$ch) zoom=$Zoom -> $Out ($([Math]::Round((Get-Item $Out).Length/1KB,0)) KB)"
