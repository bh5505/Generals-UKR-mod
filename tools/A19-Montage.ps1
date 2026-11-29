# A19-Montage.ps1 - build ONE small preview montage (scaled) from a list of captures.
# This is the controlled preview channel: the agent views the montage file once, never the
# full-resolution captures.
param(
  [string]$Paths = '',
  [string]$ListFile = '',
  [int]$CellW = 320,
  [int]$CellH = 240,
  [string]$Out = 'mod\work\ui\preview-montage.png',
  [string]$Label = ''
)
$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.Drawing
if ($ListFile) {
  $list = @(Get-Content -LiteralPath $ListFile | Where-Object { "$_".Trim() -and -not "$_".Trim().StartsWith('#') })
} else {
  $list = @("$Paths" -split ',')
}
$list = @($list | ForEach-Object { "$_".Trim() } | Where-Object { $_ })
if ($list.Count -eq 0) { throw 'no paths' }
Write-Output ("montage: {0} frame(s)" -f $list.Count)
$m = New-Object System.Drawing.Bitmap($CellW, ($list.Count * $CellH))
$g = [System.Drawing.Graphics]::FromImage($m)
$g.InterpolationMode = [System.Drawing.Drawing2D.InterpolationMode]::HighQualityBicubic
$i = 0
foreach ($p in $list) {
  if ("$p".Length -lt 5) { throw ("bad path token: [{0}] type={1}" -f $p, $p.GetType().Name) }
  $resolved = (Resolve-Path -LiteralPath $p).Path
  $img = [System.Drawing.Image]::FromFile($resolved)
  $g.DrawImage($img, 0, ($i * $CellH), $CellW, $CellH)
  $img.Dispose()
  Write-Output ("  + {0}" -f (Split-Path $p -Leaf))
  $i++
}
$g.Dispose()
$m.Save($Out, [System.Drawing.Imaging.ImageFormat]::Png)
$m.Dispose()
Write-Output "saved $Out ($CellW x $($i*$CellH))"
