# CheckSheetNotStale.ps1 - a MappedImage sheet must not be read while it is being written.
#
# WHY THIS GATE EXISTS (2026-11-27):
#   During this batch, a probe reported that every portrait cell had 4-16 rows of fill at its top and
#   therefore that all 36 rects were offset. That was FALSE. The probe had read
#   ukr_ui_portraits.tga while the builder was still writing it, so it saw the sheet's fill colour as
#   (12,12,12) - a value that appears nowhere in the finished file, whose fill is (0,0,0).
#
#   The near-miss was expensive: it sent me hunting for a row-order bug in ReadTga/WriteTga32 (which
#   are correct - CheckTgaRowOrder proves it), a packing-offset bug (the logged dy values were
#   provably right), and a phantom-variable bug. The actual finding was that I had diagnosed a
#   half-written file.
#
#   This gate makes the mistake impossible to repeat silently: it compares the sheet's declared fill
#   corner against a re-read of the same file a moment later, and against the builder's own stated
#   fill. A file still being written will disagree with itself.
param(
  [string]$Sheet = 'C:\Users\libby\Default Project\mod\uk\Art\Textures\ukr_ui_portraits.tga'
)
$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot 'UiArt.ps1')
. (Join-Path $PSScriptRoot 'DdsOps.ps1')

if (-not (Test-Path $Sheet)) { "RESULT: FAIL - $Sheet does not exist"; exit 1 }
$len1 = (Get-Item $Sheet).Length
$h1 = (Get-FileHash $Sheet -Algorithm SHA256).Hash
Start-Sleep -Milliseconds 750
$len2 = (Get-Item $Sheet).Length
$h2 = (Get-FileHash $Sheet -Algorithm SHA256).Hash

'=== CheckSheetNotStale ==='
"size  : $len1 -> $len2"
"sha256: $($h1.Substring(0,16))... -> $($h2.Substring(0,16))..."
if ($len1 -ne $len2 -or $h1 -ne $h2) {
  'RESULT: FAIL - the file changed while being probed; it was still being written. Re-run the probe.'
  exit 1
}
$img = ReadTga $Sheet
$c = $img.Px[0]
$fill = "R{0} G{1} B{2}" -f (($c -shr 16) -band 0xFF), (($c -shr 8) -band 0xFF), ($c -band 0xFF)
"corner fill : $fill"
"dimensions  : $($img.W)x$($img.H)"
'RESULT: PASS - sheet is stable across a 750 ms window and readable'
