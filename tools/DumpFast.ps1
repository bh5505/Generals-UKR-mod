# DumpFast.ps1 - fast minidump read: exception record (code, address) + module list,
# so a crash address can be attributed to the owning module.
param([Parameter(Mandatory=$true)][string]$Dmp)
$ErrorActionPreference = 'Stop'
$fs = [System.IO.File]::OpenRead($Dmp)
$br = New-Object System.IO.BinaryReader($fs)
if ($br.ReadUInt32() -ne 0x504D444D) { throw 'not a minidump' }
$null = $br.ReadUInt32()
$numStreams = $br.ReadUInt32()
$dirRva = $br.ReadUInt32()
$fs.Position = $dirRva
$streams = @{}
for ($i = 0; $i -lt $numStreams; $i++) {
  $t = $br.ReadUInt32(); $sz = $br.ReadUInt32(); $rva = $br.ReadUInt32()
  if ($t -ne 0) { $streams[[int]$t] = @{ Rva = $rva; Size = $sz } }
}
"Dump : " + (Split-Path $Dmp -Leaf)
"Streams present: " + (($streams.Keys | Sort-Object) -join ',')

# ---- module list (type 4) ----
$mods = @()
if ($streams.ContainsKey(4)) {
  $streamStart = $streams[4].Rva
  $fs.Position = $streamStart
  $nmod = $br.ReadUInt32()
  $entryStart = $streamStart + 4
  for ($i = 0; $i -lt $nmod; $i++) {
    $e = $entryStart + ($i * 108)
    $fs.Position = $e
    $base = $br.ReadUInt64()
    $size = $br.ReadUInt32()
    $fs.Position = $e + 20
    $nameRva = $br.ReadUInt32()
    $fs.Position = $nameRva
    $len = $br.ReadUInt32()
    $buf = $br.ReadBytes([int]$len)
    $name = [System.Text.Encoding]::Unicode.GetString($buf)
    $mods += [pscustomobject]@{ Base = $base; Size = $size; Name = $name }
  }
}
"Modules: $($mods.Count)"

# ---- exception stream (type 6) ----
if ($streams.ContainsKey(6)) {
  $fs.Position = $streams[6].Rva
  $tid = $br.ReadUInt32()
  $null = $br.ReadUInt32()
  $code = $br.ReadUInt32()
  $flags = $br.ReadUInt32()
  $null = $br.ReadUInt64()
  $addr = $br.ReadUInt64()
  $nparam = $br.ReadUInt32()
  $null = $br.ReadUInt32()
  $params = @()
  for ($i = 0; $i -lt 15; $i++) { $params += $br.ReadUInt64() }
  '--- EXCEPTION ---'
  '  thread id  : 0x{0:X}' -f $tid
  '  code       : 0x{0:X8}' -f $code
  $codeName = 'unknown'
  if ($code -eq 0xC0000005) { $codeName = 'ACCESS_VIOLATION' }
  elseif ($code -eq 0xC000001D) { $codeName = 'ILLEGAL_INSTRUCTION' }
  elseif ($code -eq 0xC0000094) { $codeName = 'INTEGER_DIVIDE_BY_ZERO' }
  elseif ($code -eq 0xC00000FD) { $codeName = 'STACK_OVERFLOW' }
  elseif ($code -eq 0x80000003) { $codeName = 'BREAKPOINT (assert)' }
  elseif ($code -eq 0xC0000409) { $codeName = 'STACK_BUFFER_OVERRUN / fail-fast' }
  elseif ($code -eq 0xE06D7363) { $codeName = 'CPP_EXCEPTION (uncaught throw)' }
  elseif ($code -eq 0xC0000374) { $codeName = 'HEAP_CORRUPTION' }
  '  meaning    : ' + $codeName
  '  address    : 0x{0:X}' -f $addr
  if ($nparam -gt 0) { '  p0 / p1    : 0x{0:X}  0x{1:X}' -f $params[0], $params[1] }
  $owner = $mods | Where-Object { $addr -ge $_.Base -and $addr -lt ($_.Base + $_.Size) } | Select-Object -First 1
  if ($owner) {
    '  >>> FAULT IN: ' + (Split-Path $owner.Name -Leaf) + '  (+0x{0:X})' -f ($addr - $owner.Base)
  } else { '  >>> address not inside any loaded module' }
  '--- modules around fault (exe + engine) ---'
  $mods | Where-Object { $_.Name -match 'Generals|WW|gameeng|\.exe$' } | ForEach-Object {
    '  {0,-34} base=0x{1:X} size=0x{2:X}' -f (Split-Path $_.Name -Leaf), $_.Base, $_.Size
  }
} else { 'no exception stream' }
$fs.Close()
