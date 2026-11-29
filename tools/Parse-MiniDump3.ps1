# Parse-MiniDump3.ps1 - scan crash-thread stacks for REAL Generals.exe code pointers.
# Filter: byte pattern [lo, hi, mid, 0x00] with hi != 0x00 (UTF-16 text gives 0x00XX00XX
# alternation; real code pointers are 0x004xxxxx-0x00A4xxxx = byte3=0x00, byte2 in 0x40..0xA4,
# byte1 != 0).
param([Parameter(Mandatory=$true)][string]$Path,
      [string]$MainModule = 'Generals.exe')
$fs = [System.IO.File]::OpenRead($Path)
$br = New-Object System.IO.BinaryReader($fs)
$br.ReadBytes(4) | Out-Null
$null = $br.ReadUInt32(); $num = $br.ReadUInt32(); $rva = $br.ReadUInt32()
$fs.Position = $rva
$dirs = @()
for ($i = 0; $i -lt $num; $i++) { $dirs += @{ Type = $br.ReadUInt32(); Size = $br.ReadUInt32(); Rva = $br.ReadUInt32() } }

# find Generals.exe range (module walk with correct stride: base(8) size(4) chk(4) ts(4) nameRva(4) skip(84))
$gb = 0; $gs = 0
foreach ($d in $dirs) {
  if ($d.Type -ne 4) { continue }
  $fs.Position = $d.Rva
  $count = $br.ReadUInt32()
  for ($i = 0; $i -lt $count; $i++) {
    $base = $br.ReadUInt64(); $size = $br.ReadUInt32()
    $after = $fs.Position + 12   # chk+ts already consumed; skip chk was read? no: base(8) size(4) then chk(4) ts(4) nameRva(4) = 16 more
    $chk = $br.ReadUInt32(); $ts = $br.ReadUInt32(); $nameRva = $br.ReadUInt32()
    $after = $fs.Position
    $fs.Position += 84
    $posAfter = $fs.Position
    $fs.Position = $nameRva
    $len = $br.ReadUInt32()
    $name = [System.Text.Encoding]::Unicode.GetString($br.ReadBytes($len))
    $fs.Position = $posAfter
    if ($name -match ([regex]::Escape($MainModule) + '$')) { $gb = $base; $gs = $size }
  }
}
'Generals.exe: 0x{0:X} - 0x{1:X}' -f $gb, ($gb + $gs)

# threads
$threads = @()
foreach ($d in $dirs) {
  if ($d.Type -ne 3) { continue }
  $fs.Position = $d.Rva
  $tc = $br.ReadUInt32()
  for ($i = 0; $i -lt $tc; $i++) {
    $tid = $br.ReadUInt32(); $sc = $br.ReadUInt32(); $pc = $br.ReadUInt32(); $pr = $br.ReadUInt32()
    $teb = $br.ReadUInt64()
    $stkStart = $br.ReadUInt64(); $stkSize = $br.ReadUInt32(); $stkRva = $br.ReadUInt32()
    $ctxSize = $br.ReadUInt32(); $ctxRva = $br.ReadUInt32()
    $threads += @{ Id = $tid; Start = $stkStart; Size = $stkSize; Rva = $stkRva; CtxRva = $ctxRva }
  }
}

foreach ($t in $threads) {
  if ($t.Size -eq 0 -or $t.Size -gt 2MB) { continue }
  # locate the stack bytes: thread record's Stack.Rva may be 0; match by StartOfMemoryRange in MemoryListStream
  $range = $null
  foreach ($r in $memRanges) {
    if ($r.Start -eq $t.Start -and $r.Size -eq $t.Size) { $range = $r; break }
  }
  if (-not $range) {
    foreach ($r in $memRanges) {
      if ($t.Start -ge $r.Start -and ($t.Start + $t.Size) -le ($r.Start + $r.Size)) { $range = $r; break }
    }
  }
  if (-not $range) { continue }
  $fs.Position = [int64]$range.Rva
  $stk = $br.ReadBytes([int]$range.Size)
  # real code-pointer candidates
  $cands = New-Object System.Collections.Generic.List[int]
  for ($o = 0; $o -le $stk.Count - 4; $o += 4) {
    $b3 = $stk[$o+3]; $b2 = $stk[$o+2]; $b1 = $stk[$o+1]; $b0 = $stk[$o]
    if ($b3 -eq 0 -and $b2 -ge 0x40 -and $b2 -le 0xA4 -and $b1 -ne 0) {
      $v = $b0 -bor ($b1 -shl 8) -bor ($b2 -shl 16) -bor ($b3 -shl 24)
      if ($v -ge $gb -and $v -lt ($gb + $gs)) { $cands.Add($o -bor ($v -shl 32)) }
    }
  }
  if ($cands.Count -eq 0) { continue }
  '--- thread {0}: stack {1} bytes, {2} real code-pointer candidates' -f $t.Id, $stk.Count, $cands.Count
  $shown = 0
  foreach ($c in $cands) {
    if ($shown -ge 16) { break }
    $o = $c -band 0xFFFFFFFF; $v = [int64]($c -shr 32) -band 0xFFFFFFFF
    '   off {0,5}  Generals+0x{1:X}' -f $o, ($v - $gb)
    $shown++
  }
}
$fs.Close()
