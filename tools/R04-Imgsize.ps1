# R04-Imgsize.ps1 - print width x height of PNG files given a glob (no image into context).
param([Parameter(Mandatory=$true)][string]$Glob)
$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.Drawing
foreach ($f in (Get-ChildItem $Glob -File)) {
  $i = [System.Drawing.Bitmap]::new($f.FullName)
  '{0,-46} {1}x{2}  {3} KB' -f $f.Name, $i.Width, $i.Height, [int]($f.Length/1024)
  $i.Dispose()
}
