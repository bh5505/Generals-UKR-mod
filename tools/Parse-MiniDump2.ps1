# Parse-MiniDump2.ps1 - walk ThreadListStream + MemoryListStream; for each thread whose stack
# memory is captured, scan for return addresses inside Generals.exe's image range and print
# the bottom-up candidate chain. Poor man's stack walk: deepest frames = original fault.
param([Parameter(Mandatory=$true)][string]$Path,
      [string]$MainModule = 'Generals.exe',
      [string]$GameDir = 'C:\Program Files\EA Games\Command and Conquer Generals Zero Hour\Command and Conquer Generals Zero Hour')

$fs = [System.IO.File]::OpenRead($Path)
$br = New-Object System.IO.BinaryReader($fs)
$br.ReadBytes(4) | Out-Null
$null = $br.ReadUInt32(); $num = $br.ReadUInt32(); $rva = $br.ReadUInt32()
$fs.Position = $rva
$dirs = @()
for ($i = 0; $i -lt $num; $i++) { $dirs += @{ Type = $br.ReadUInt32(); Size = $br.ReadUInt32(); Rva = $br.ReadUInt32() } }

# module list -> find Generals.exe base/size
$generalsBase = 0; $generalsSize = 0
foreach ($d in $dirs) {
  if ($d.Type -ne 4) { continue }
  $fs.Position = $d.Rva
  $count = $br.ReadUInt32()
  for ($i = 0; $i -lt $count; $i++) {
    $base = $br.ReadUInt64(); $size = $br.ReadUInt32()
    $pos = $fs.Position
    $fs.Position += 16   # chk, ts, nameRva
    $fs.Position += 84   # versioninfo etc
    $nameRva = [BitConverter]::ToUInt32((Read-Back), 0)
    $fs.Position = $pos
  }
}
# simpler: re-walk cleanly
$fs.Position = 0
$br2 = New-Object System.IO.BinaryReader($fs)
$fs.Position = $rva
$modList = $null
foreach ($d in $dirs) { if ($d.Type -eq 4) { $modList = $d } }
$fs.Position = $modList.Rva
$count = $br2.ReadUInt32()
for ($i = 0; $i -lt $count; $i++) {
  $base = $br2.ReadUInt64(); $size = $br2.ReadUInt32()
  $nameRvaPos = $fs.Position + 12   # after chk(4) ts(4) -> nameRva at +8
  $fs.Position += 8
  $nameRva = $br2.ReadUInt32()
  $fs.Position += 84
  $nameRvaPos = $fs.Position
  $fs.Position = $nameRva
  $len = $br2.ReadUInt32()
  $name = [System.Text.Encoding]::Unicode.GetString($br2.ReadBytes($len))
  $fs.Position = $nameRvaPos
  if ($name -match ([regex]::Escape($MainModule) + '$')) { $generalsBase = $base; $generalsSize = $size }
}
"Generals.exe base 0x{0:X} size 0x{1:X}" -f $generalsBase, $generalsSize

# memory list: ranges of captured memory
$memRanges = @()
foreach ($d in $dirs) {
  if ($d.Type -eq 5) { # MemoryListStream
    $fs.Position = $d.Rva
    $mc = $br2.ReadUInt32()
    for ($i = 0; $i -lt $mc; $i++) {
      $start = $br2.ReadUInt64(); $dsize = $br2.ReadUInt32(); $mrva = $br2.ReadUInt32()
      $memRanges += @{ Start = $start; Size = $dsize; Rva = $mrva; Data = $null }
    }
  }
  if ($d.Type -eq 9) { # Memory64ListStream
    $fs.Position = $d.Rva
    $mc = $br2.ReadUInt64(); $baseRva = $br2.ReadUInt64()
    $cur = $baseRva
    for ($i = 0; $i -lt $mc; $i++) {
      $start = $br2.ReadUInt64(); $dsize = $br2.ReadUInt64()
      $memRanges += @{ Start = $start; Size = $dsize; Rva = $cur; Data = $null }
      $cur += $dsize
    }
  }
}
"captured memory ranges: $($memRanges.Count)"

# thread list
$threads = @()
foreach ($d in $dirs) {
  if ($d.Type -ne 3) { continue }
  $fs.Position = $d.Rva
  $tc = $br2.ReadUInt32()
  for ($i = 0; $i -lt $tc; $i++) {
    $tid = $br2.ReadUInt32(); $sc = $br2.ReadUInt32(); $pc = $br2.ReadUInt32(); $pr = $br2.ReadUInt32()
    $teb = $br2.ReadUInt64()
    $stkStart = $br2.ReadUInt64(); $stkSize = $br2.ReadUInt32(); $stkRva = $br2.ReadUInt32()
    $ctxSize = $br2.ReadUInt32(); $ctxRva = $br2.ReadUInt32()
    $threads += @{ Id = $tid; StackStart = $stkStart; StackSize = $stkSize; StackRva = $stkRva }
  }
}
"threads: $($threads.Count)"

# for each thread: pull its stack bytes, scan for pointers into Generals.exe
foreach ($t in $threads) {
  if ($t.StackSize -eq 0 -or $t.StackSize -gt 1048576) { continue }
  $fs.Position = $t.StackRva
  $stk = $br2.ReadBytes($t.StackSize)
  if ($stk.Count -lt 8) { continue }
  # EIP candidates: every 4-byte aligned value inside Generals range
  $cands = New-Object System.Collections.Generic.List[object]
  for ($o = 0; $o -le $stk.Count - 4; $o += 4) {
    $v = [BitConverter]::ToUInt32($stk, $o)
    if ($v -ge $generalsBase -and $v -lt ($generalsBase + $generalsSize)) {
      $cands.Add([pscustomobject]@{ Off = $o; Addr = $v; Rva = ($v - $generalsBase) })
    }
  }
  if ($cands.Count -eq 0) { continue }
  '--- thread {0}: stack {1} bytes, {2} Generals.exe pointers (first 14 from deepest)' -f $t.Id, $stk.Count, $cands.Count
  # deepest = smallest stack address -> lowest offset is deepest frame? Stack grows down: low offsets = older/deeper frames.
  $cands | Select-Object -First 14 | ForEach-Object { '   {0}  Generals+0x{1:X}' -f $_.Off, $_.Rva }
}
$fs.Close()
