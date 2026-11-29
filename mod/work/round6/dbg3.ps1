$root='C:\Users\libby\Default Project'
$tex=Join-Path $root 'mod\uk\Art\Textures'
$raw=[System.IO.File]::ReadAllBytes((Join-Path $tex 'ukr_ui_portraits.tga'))
$sheetWide=[int]$raw[12] -bor ([int]$raw[13] -shl 8)
$cells=@(
 @('UkrPortrait_ArmourPlant',745,101,120,96,'ukr_ui_portraits.tga'),
 @('UkrPortrait_VolunteerCentre',1,201,120,96,'ukr_ui_portraits.tga'),
 @('UkrSSScudStorm',187,101,60,48,'ukr_ui_cameos.tga')
)
foreach($c in $cells){
  $w2 = $sheetWide
  if($c[5] -eq 'ukr_ui_cameos.tga'){
    $r2=[System.IO.File]::ReadAllBytes((Join-Path $tex 'ukr_ui_cameos.tga'))
    $w2=[int]$r2[12] -bor ([int]$r2[13] -shl 8)
    $raw=$r2
  } else {
    $raw=[System.IO.File]::ReadAllBytes((Join-Path $tex 'ukr_ui_portraits.tga'))
    $w2=[int]$raw[12] -bor ([int]$raw[13] -shl 8)
  }
  $set=New-Object 'System.Collections.Generic.HashSet[int]'
  for($yy=0;$yy -lt $c[4];$yy++){
    for($xx=0;$xx -lt $c[3];$xx++){
      $sp=18+(($c[2]+$yy)*$w2*4)+($c[1]+$xx)*4
      [void]$set.Add(([int]$raw[$sp+2] -shl 16) -bor ([int]$raw[$sp+1] -shl 8) -bor [int]$raw[$sp])
    }
  }
  '{0,-28} colours={1,6}' -f $c[0], $set.Count
}
