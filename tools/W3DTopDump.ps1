# W3DTopDump.ps1 - dump top-level chunks of a w3d + name fields of header sub-chunks
param([Parameter(Mandatory=$true)][string]$Path)
$ErrorActionPreference = 'Stop'
$b = [System.IO.File]::ReadAllBytes($Path)
function U32([byte[]]$d, [int]$o) { return ([int]$d[$o]) -bor ([int]$d[$o+1] -shl 8) -bor ([int]$d[$o+2] -shl 16) -bor ([int]$d[$o+3] -shl 24) }
function StrAt([byte[]]$d, [int]$o, [int]$n) { $e = $o; while ($e -lt ($o + $n) -and $d[$e] -ne 0) { $e++ }; [System.Text.Encoding]::ASCII.GetString($d, $o, $e - $o) }
$pos = 0
while ($pos + 8 -le $b.Length) {
  $cid = U32 $b $pos
  $raw = U32 $b ($pos + 4)
  $size = $raw -band 0x7FFFFFFF
  $data = $pos + 8
  $sub = [bool]($raw -band 0x80000000)
  $info = ''
  if ($sub) {
    # scan direct children for known headers
    $p = $data; $kids = @()
    while (($p + 8) -le ($data + $size)) {
      $cid2 = U32 $b $p
      $raw2 = U32 $b ($p + 4)
      $size2 = $raw2 -band 0x7FFFFFFF
      $data2 = $p + 8
      $cend2 = $data2 + $size2
      switch ($cid2) {
        0x101 { $kids += ('HIER:V={0} NAME=[{1}]' -f (U32 $b $data2), (StrAt $b ($data2 + 8) 16)) }
        0x201 { $kids += ('ANIM:V={0} NAME=[{1}] HIER=[{2}]' -f (U32 $b $data2), (StrAt $b ($data2 + 4) 16), (StrAt $b ($data2 + 20) 16)) }
        0x281 { $kids += ('CPANIM:V={0} NAME=[{1}] HIER=[{2}]' -f (U32 $b $data2), (StrAt $b ($data2 + 4) 16), (StrAt $b ($data2 + 20) 16)) }
        0x701 { $kids += ('HLOD:LODs={0} NAME=[{1}] HIER=[{2}]' -f (U32 $b ($data2 + 4)), (StrAt $b ($data2 + 8) 16), (StrAt $b ($data2 + 24) 16)) }
        0x301 { $kids += ('HMODEL: NAME=[{0}] HIER=[{1}]' -f (StrAt $b ($data2 + 4) 16), (StrAt $b ($data2 + 20) 16)) }
      }
      $p = $cend2
    }
    $info = ($kids -join '  ')
  }
  "{0,-10} size={1,8} {2}  {3}" -f ('0x' + ('{0:X8}' -f $cid)), $size, $(if ($sub) { 'SUB' } else { 'data' }), $info
  $pos = $data + $size
}
