. 'C:\Users\libby\Default Project\tools\DdsOps.ps1'
# known pattern: pixel(i) = A=(i%256) R=(i%250) G=(i%240) B=(i%230)
$w = 8; $h = 8
$px = New-Object 'int[]' ($w * $h)
for ($i = 0; $i -lt 64; $i++) {
  $a = $i % 256; $r = $i % 250; $g = $i % 240; $b = $i % 230
  $px[$i] = ($a -shl 24) -bor ($r -shl 16) -bor ($g -shl 8) -bor $b
}
$tp = 'C:\Users\libby\Default Project\mod\work\_rt.tga'
$sz = WriteTga32 $tp $w $h $px
"written $sz bytes (expect 18+512=530)"
$b = [System.IO.File]::ReadAllBytes($tp)
"header: " + (($b[0..17] | ForEach-Object { $_.ToString('X2') }) -join ' ')
"row0px0 bytes: " + (($b[18..21] | ForEach-Object { $_.ToString('X2') }) -join ' ')
"last px bytes: " + (($b[526..529] | ForEach-Object { $_.ToString('X2') }) -join ' ')
$r2 = ReadTga $tp
# bottom-up storage: image px0 (top-left) <- file pixel 56 (A=R=G=B=56); image px56 (bottom-left) <- file pixel 0
"readback px0:  0x{0:X8} (expect 0x38383838)" -f $r2.Px[0]
"readback px1:  0x{0:X8} (expect 0x39393939)" -f $r2.Px[1]
"readback px56: 0x{0:X8} (expect 0x00000000)" -f $r2.Px[56]
"readback px63: 0x{0:X8} (expect 0x07070707)" -f $r2.Px[63]
"full match: " + (-not (Compare-Object $r2.Px $px))
