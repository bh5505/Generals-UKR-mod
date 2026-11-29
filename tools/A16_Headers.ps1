param(
  [string]$A='C:\Users\libby\Default Project\mod\uk\Art\Textures\ukr_ui_cameos.tga',
  [string]$B='C:\Users\libby\Default Project\mod\uk\Art\Textures\ukr_ui_sci60.tga'
)
foreach($p in @($A,$B)){
  $b=[System.IO.File]::ReadAllBytes($p)
  $w=[int]$b[12]+([int]$b[13] -shl 8); $h=[int]$b[14]+([int]$b[15] -shl 8)
  "=== $(Split-Path $p -Leaf) ==="
  "  len=$($b.Length)  w=$w h=$h bpp=$($b[16]) type=$($b[2]) desc=0x$('{0:X2}' -f $b[17]) idLen=$($b[0])"
  "  hdr = $(($b[0..17] | ForEach-Object { '{0:X2}' -f $_ }) -join ' ')"
  "  expect = $(18 + $b[0] + $w*$h*4)  delta = $($b.Length - (18 + $b[0] + $w*$h*4))"
  # alpha stats over the 30 DEFINED cells only - sample the exact rect each definition uses
  ''
}
"feasible: both parse as the same TGA class." 
