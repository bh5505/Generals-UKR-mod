param([string]$Path)
$b = [System.IO.File]::ReadAllBytes($Path)
function U32($o) { [BitConverter]::ToUInt32($b, $o) }
function U64($o) { [BitConverter]::ToUInt64($b, $o) }

if (-not ([System.Text.Encoding]::ASCII.GetString($b,0,4) -eq 'MDMP')) { throw "not a minidump" }
$numStreams = U32 8
$dirRVA = U32 12
Write-Output ("streams: {0} dirRVA=0x{1:x}" -f $numStreams, $dirRVA)

$streams = @{}
for ($i = 0; $i -lt $numStreams; $i++) {
  $o = $dirRVA + $i*12
  $type = U32 $o; $rva = U32 ($o+4); $size = U32 ($o+8)
  $streams[$type] = [pscustomobject]@{ rva=$rva; size=$size }
  $names = @{1='SystemInfo';2='ThreadList';3='ModuleList';4='MemoryList';5='Exception';6='SysMemInfo';7='ThreadNames';8='CodeView';9='ExcRecord';10='Misc';16='HandleTable';17='UnloadedModule';18='FunctionTable';21='ImageHashMap';22='Virtual'}
  Write-Output ("  stream 0x{0:x} rva=0x{1:x} size={2} {3}" -f $type, $rva, $size, $names[$type])
}

# Exception stream (5)
if ($streams[5]) {
  $e = $streams[5].rva
  $tid = U32 $e
  $code = U32 ($e+4)
  Write-Output ("EXCEPTION: thread={0} code=0x{1:x8}" -f $tid, $code)
  $exAddr = U64 ($e+20)
  $flags = U32 ($e+8)
  Write-Output ("  address=0x{0:x} flags=0x{1:x}" -f $exAddr, $flags)
}

# Modules (3)
$mods = @()
if ($streams[3]) {
  $m = $streams[3].rva
  $n = U32 $m
  for ($i = 0; $i -lt $n; $i++) {
    $o = $m + 4 + $i*64
    $base = U64 $o
    $size = U32 ($o+8)
    $nameRva = U32 ($o+24)
    $end = $nameRva
    while ($end -lt $b.Count -and $b[$end] -ne 0) { $end++ }
    $name = [System.Text.Encoding]::ASCII.GetString($b, $nameRva, $end - $nameRva)
    $mods += [pscustomobject]@{ base=$base; size=$size; name=$name }
    Write-Output ("MOD: 0x{0:x8}-0x{1:x8} ({2,10}) {3}" -f $base, ($base+$size), $size, $name)
  }
}

# Threads (2)
if ($streams[2]) {
  $t = $streams[2].rva
  $n = U32 $t
  Write-Output ("threads: {0}" -f $n)
  for ($i = 0; $i -lt $n; $i++) {
    $o = $t + 4 + $i*64
    $tid = U32 $o
    $ctxRVA = U32 ($o+12)
    $eip = U32 ($ctxRVA + 0x4C)
    $esp = U32 ($ctxRVA + 0x38)
    $mod = $mods | Where-Object { $eip -ge $_.base -and $eip -lt ($_.base + $_.size) } | Select-Object -First 1
    $info = if ($mod) { ("{0}+0x{1:x}" -f ([System.IO.Path]::GetFileName($mod.name)), ($eip - $mod.base)) } else { "?" }
    Write-Output ("  thread {0}: EIP=0x{1:x} ESP=0x{2:x}  [{3}]" -f $tid, $eip, $esp, $info)
  }
}

# Memory list (4)
if ($streams[4]) {
  $m = $streams[4].rva
  $n = U32 $m
  Write-Output ("memory ranges: {0}" -f $n)
  $mem = @()
  for ($i = 0; $i -lt $n; $i++) {
    $o = $m + 4 + $i*24
    $base = U64 $o
    $size = U32 ($o+8)
    $rva = U32 ($o+12)
    $mem += [pscustomobject]@{ base=$base; size=$size; rva=$rva }
    Write-Output ("  MEM: 0x{0:x8} size={1} rva=0x{2:x}" -f $base, $size, $rva)
  }
  # stack walk for thread 0 (and any thread in exception stream): read memory from ESP up to ESP+64K
  if ($streams[2] -and $mods.Count -gt 0) {
    $t = $streams[2].rva
    $n = U32 $t
    for ($i = 0; $i -lt $n; $i++) {
      $o = $t + 4 + $i*64
      $tid = U32 $o
      $ctxRVA = U32 ($o+12)
      $esp = U32 ($ctxRVA + 0x38)
      $range = $mem | Where-Object { $esp -ge $_.base -and $esp -lt ($_.base + $_.size) } | Select-Object -First 1
      if (-not $range) { continue }
      $fileOff = $range.rva + [int64]($esp - $range.base)
      Write-Output ("--- thread {0} stack from ESP=0x{1:x} (first 32 dwords, module-resolved) ---" -f $tid, $esp)
      for ($j = 0; $j -lt 32; $j++) {
        $fo = $fileOff + $j*4
        if ($fo + 4 -gt $b.Count) { break }
        $v = U32 $fo
        if ($v -eq 0) { continue }
        $mod = $mods | Where-Object { $v -ge $_.base -and $v -lt ($_.base + $_.size) } | Select-Object -First 1
        if ($mod) {
          Write-Output ("  +0x{0:x3}: 0x{1:x}  {2}+0x{3:x}" -f ($j*4), $v, ([System.IO.Path]::GetFileName($mod.name)), ($v - $mod.base))
        }
      }
    }
  }
}
