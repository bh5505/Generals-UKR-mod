$ErrorActionPreference='Stop'
$root='C:\Users\libby\Default Project'
$here = Join-Path $root 'mod\work\review-ring\r6'
Add-Type -TypeDefinition ([IO.File]::ReadAllText((Join-Path $here 'R6Img.cs'))) -ReferencedAssemblies @('System','System.Core','System.Drawing') -Language CSharp
$im=[R6Img.Img]::Load((Join-Path $root 'mod\uk\Art\Textures\ukr_ui_portraits.tga'))
Write-Host ("portraits sheet " + $im.W + "x" + $im.H)
# cells are 120x96 on a 124x100 pitch. Extract the first 12 cells as a strip.
$out = Join-Path $here 'sheetcells'
New-Item -ItemType Directory -Force -Path $out | Out-Null
$n=0
foreach($id in @('T72','T64','Abrams','TrophyTank')){
  $c = New-Object 'R6Img.Img'; $c.W=120; $c.H=96; $c.A=New-Object int[] (120*96)
  $idx = switch($id){ 'T72'{0} 'T64'{1} 'Abrams'{2} 'TrophyTank'{3} }
  $cx = ($idx % 8) * 124; $cy = [int][Math]::Floor($idx/8) * 100
  for($y=0;$y -lt 96;$y++){ for($x=0;$x -lt 120;$x++){ $c.A[$y*120+$x] = $im.A[($cy+$y)*$im.W + ($cx+$x)] } }
  $c.SavePng((Join-Path $out ('sheet_' + $id + '.png')))
  $n++
}
Write-Host ("wrote " + $n + " cells")
