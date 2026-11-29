# DdsSizeCheck.ps1 - hexdump header of legacy DDS + decode dims via ReadDds
param([Parameter(Mandatory=$true)][string]$Path)
$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot 'DdsOps.ps1')
$b = [System.IO.File]::ReadAllBytes($Path)
"file size: $($b.Length)"
"magic: " + (($b[0..3] | ForEach-Object { [char]$_ }) -join '')
"header u32s:"
for ($o = 4; $o -lt 128; $o += 4) {
  $v = [int]$b[$o] + ([int]$b[$o+1] -shl 8) + ([int]$b[$o+2] -shl 16) + ([int]$b[$o+3] -shl 24)
  "  @{0,3}: {1,10} (0x{1:X8})" -f $o, $v
}
$r = ReadDds $Path
"ReadDds: W=$($r.W) H=$($r.H) levels=$($r.Levels.Count) px0=0x{0:X8}" -f $r.Levels[0][0]
