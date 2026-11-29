# mkdt.ps1 - build a scratch texture dir with every texture box-downsampled by factor F.
# Approximates a deeper mip level (what the engine samples at cameo scale) to test whether the
# renderer's black-blob failure is the missing mip chain. ASCII only.
param(
  [int]$F = 8,
  [string]$OutDir = 'mod\work\review-ring\r6\texdt'
)
$ErrorActionPreference = 'Stop'
$here = 'C:\Users\libby\Default Project\mod\work\review-ring\r6'
if (-not ('R6Img.Img' -as [type])) {
  Add-Type -TypeDefinition ([IO.File]::ReadAllText((Join-Path $here 'R6Img.cs'))) -ReferencedAssemblies @('System','System.Core','System.Drawing') -Language CSharp
}
New-Item -ItemType Directory -Force -Path $OutDir | Out-Null
$src = 'C:\Users\libby\Default Project\mod\uk\Art\Textures'

$done = 0
$skipped = 0
$list = Get-ChildItem -LiteralPath $src -Filter 'ukr_*.tga'
Write-Host ('source textures: ' + @($list).Count)
foreach ($fi in @($list)) {
  Copy-Item -LiteralPath $fi.FullName -Destination (Join-Path $OutDir $fi.Name) -Force
  $im = [R6Img.Img]::Load($fi.FullName)
  $w = [int][Math]::Floor($im.W / $F)
  $h = [int][Math]::Floor($im.H / $F)
  if ($w -lt 2 -or $h -lt 2) { $skipped++; continue }
  $o = New-Object 'R6Img.Img'
  $o.W = $w
  $o.H = $h
  $o.A = New-Object int[] ($w * $h)
  $o.Name = $fi.Name
  for ($y = 0; $y -lt $h; $y++) {
    for ($x = 0; $x -lt $w; $x++) {
      $sr = 0; $sg = 0; $sb = 0; $k = 0
      for ($dy = 0; $dy -lt $F; $dy++) {
        for ($dx = 0; $dx -lt $F; $dx++) {
          $c = $im.A[(($y * $F) + $dy) * $im.W + (($x * $F) + $dx)]
          $sr += (($c -shr 16) -band 0xFF)
          $sg += (($c -shr 8) -band 0xFF)
          $sb += ($c -band 0xFF)
          $k++
        }
      }
      $rr = [int][Math]::Round($sr / $k)
      $gg = [int][Math]::Round($sg / $k)
      $bb = [int][Math]::Round($sb / $k)
      $o.A[($y * $w) + $x] = ([int64]0xFF000000 -bor ($rr -shl 16) -bor ($gg -shl 8) -bor $bb)
    }
  }
  $o.SaveTga((Join-Path $OutDir $fi.Name))
  $done++
}
Write-Host ('downsampled ' + $done + ' textures by ' + $F + 'x, skipped ' + $skipped + ' -> ' + $OutDir)
