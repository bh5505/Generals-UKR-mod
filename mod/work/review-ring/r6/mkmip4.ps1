$ErrorActionPreference='Stop'
$root='C:\Users\libby\Default Project'
$here = Join-Path $root 'mod\work\review-ring\r6'
Add-Type -TypeDefinition ([IO.File]::ReadAllText((Join-Path $here 'R6Img.cs'))) -ReferencedAssemblies @('System','System.Core','System.Drawing') -Language CSharp
# mip-corrected scratch set: F=4 (LOD2) for the tank, copying everything else untouched
$src = Join-Path $root 'mod\uk\Art\Textures'
$out = Join-Path $here 'texmip4'
New-Item -ItemType Directory -Force -Path $out | Out-Null
Copy-Item (Join-Path $src 'ukr_*.tga') $out -Force
$F = 4
foreach($n in @('ukr_uvlitetank.tga','ukr_uvscorpion_m.tga','ukr_l1cage_std.tga','ukr_nvtreads.tga','ukr_housecolor2.tga','ukr_extnkmzl01.tga')){
  $p = Join-Path $src $n
  $im = [R6Img.Img]::Load($p)
  $w = [int][Math]::Floor($im.W/$F); $h = [int][Math]::Floor($im.H/$F)
  if($w -lt 2 -or $h -lt 2){ continue }
  $o = New-Object 'R6Img.Img'; $o.W=$w; $o.H=$h; $o.A=New-Object int[] ($w*$h)
  for($y=0;$y -lt $h;$y++){ for($x=0;$x -lt $w;$x++){
    $sr=0;$sg=0;$sb=0;$k=0
    for($dy=0;$dy -lt $F;$dy++){ for($dx=0;$dx -lt $F;$dx++){
      $c=$im.A[(($y*$F)+$dy)*$im.W + (($x*$F)+$dx)]
      $sr += (($c -shr 16) -band 0xFF); $sg += (($c -shr 8) -band 0xFF); $sb += ($c -band 0xFF); $k++ } }
    $o.A[$y*$w+$x] = ([int64]0xFF000000 -bor ([int][Math]::Round($sr/$k) -shl 16) -bor ([int][Math]::Round($sg/$k) -shl 8) -bor [int][Math]::Round($sb/$k))
  } }
  $o.SaveTga((Join-Path $out $n))
}
Write-Host ("mip4 set ready: " + (Get-ChildItem $out -Filter 'ukr_*.tga').Count + " textures")
