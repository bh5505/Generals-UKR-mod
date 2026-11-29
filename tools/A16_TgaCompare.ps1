param(
  [string]$A='C:\Users\libby\Default Project\mod\uk\Art\Textures\ukr_ui_cameos.tga',
  [string]$B='C:\Users\libby\Default Project\mod\uk\Art\Textures\ukr_ui_sci60.tga'
)
foreach($p in @($A,$B)){
  $b=[System.IO.File]::ReadAllBytes($p)
  "=== $(Split-Path $p -Leaf)  len=$($b.Length) ==="
  "  idLen      = $($b[0])"
  "  cmapType   = $($b[1])"
  "  imgType    = $($b[2])"
  "  cmapSpec   = $($b[3..7] -join ',')"
  "  xOrigin    = $([int]$b[8] + ([int]$b[9] -shl 8))"
  "  yOrigin    = $([int]$b[10] + ([int]$b[11] -shl 8))"
  $w=[int]$b[12]+([int]$b[13] -shl 8); $h=[int]$b[14]+([int]$b[15] -shl 8)
  "  width      = $w"
  "  height     = $h"
  "  bpp        = $($b[16])"
  "  descriptor = 0x$('{0:X2}' -f $b[17])"
  "  footer     = $([System.Text.Encoding]::ASCII.GetString($b,$b.Length-26,26) -replace '[^\x20-\x7E]','.')"
  "  last 8 hex = $(($b[($b.Length-8)..($b.Length-1)] | ForEach-Object { '{0:X2}' -f $_ }) -join ' ')"
  $expect = 18 + $b[0] + $w*$h*4
  "  expected   = $expect  actual=$($b.Length)  delta=$($b.Length-$expect)"
  ''
}
"=== first 18 bytes diff ==="
$a=[System.IO.File]::ReadAllBytes($A); $c=[System.IO.File]::ReadAllBytes($B)
"cameos: $(($a[0..17] | % { '{0:X2}' -f $_ }) -join ' ')"
"sci60 : $(($c[0..17] | % { '{0:X2}' -f $_ }) -join ' ')"
"identical header: $((Compare-Object $a[0..17] $c[0..17]) -eq $null)"
''
"=== pixel payload identical? ==="
$ha=[System.Security.Cryptography.SHA256]::Create().ComputeHash($a)
$hc=[System.Security.Cryptography.SHA256]::Create().ComputeHash($c)
"cameos sha=$((($ha|%{'{0:x2}' -f $_}) -join '').Substring(0,32))"
"sci60  sha=$((($hc|%{'{0:x2}' -f $_}) -join '').Substring(0,32))"
