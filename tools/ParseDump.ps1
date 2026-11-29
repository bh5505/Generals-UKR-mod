# ParseDump.ps1 - minimal minidump parser: exception record, modules, crashing thread stack scan
param([Parameter(Mandatory=$true)][string]$Dmp)

$fs = [System.IO.File]::OpenRead($Dmp)
$br = New-Object System.IO.BinaryReader($fs)
$sig = $br.ReadUInt32()
if ($sig -ne 0x504D444D) { throw "not a minidump (sig 0x{0:X8})" -f $sig }
$version = $br.ReadUInt32()
$numStreams = $br.ReadUInt32()
$dirRva = $br.ReadUInt32()
"Dump: $Dmp"
"streams=$numStreams"

$fs.Position = $dirRva
$streams = @{}
for ($i = 0; $i -lt $numStreams; $i++) {
  $type = $br.ReadUInt32(); $size = $br.ReadUInt32(); $rva = $br.ReadUInt32()
  if ($type -ne 0) { $streams[[int]$type] = @{ Rva = $rva; Size = $size } }
}
"stream types: " + (($streams.Keys | Sort-Object) -join ',')

# --- memory64 list (type 6): raw memory regions (stacks may be here) ---
$mem64 = @()
if ($streams.ContainsKey(6)) {
  $s = $streams[6]
  $fs.Position = $s.Rva
  $nm = $br.ReadUInt32()
  for ($i = 0; $i -lt $nm; $i++) {
    $base = $br.ReadUInt64(); $size = $br.ReadUInt64()
    $mem64 += [pscustomobject]@{ Base = $base; Size = $size }
  }
  "memory64 regions ($nm):"
  $mem64 | ForEach-Object { "  0x{0:X8} len=0x{1:X8}" -f $_.Base, $_.Size }
}

# --- modules (type 10) ---
$mods = @()
if ($streams.ContainsKey(10)) {
  $s = $streams[4]
  $fs.Position = $s.Rva
  $nm = $br.ReadUInt32()
  for ($i = 0; $i -lt $nm; $i++) {
    $base = $br.ReadUInt64()
    $size = $br.ReadUInt32()
    $chk = $br.ReadUInt32()
    $ts = $br.ReadUInt32()
    $nameData = $br.ReadUInt32(); $nameRva = $br.ReadUInt32()
    $verSize = $br.ReadUInt32(); $verRva = $br.ReadUInt32()
    $unlSize = $br.ReadUInt32(); $unlRva = $br.ReadUInt32()
    $name = ''
    if ($nameRva -gt 0 -and $nameData -gt 0) {
      $fs.Position = $nameRva
      $bytes = $br.ReadBytes($nameData)
      $name = [System.Text.Encoding]::Unicode.GetString($bytes)
    }
    $mods += [pscustomobject]@{ Base = $base; Size = $size; Name = $name }
  }
  "modules ($nm):"
  $mods | ForEach-Object { "  0x{0:X8} len=0x{1:X8}  {2}" -f $_.Base, $_.Size, $_.Name }
}

# --- exception (type 3) ---
$excTid = $null
$excEip = $null
$excEsp = $null
if ($streams.ContainsKey(3)) {
  $s = $streams[3]
  $fs.Position = $s.Rva
  $raw = $br.ReadBytes($s.Size)
  # ThreadId(4) + ExceptionCode(4) + ExceptionFlags(4) + ExceptionRecord(8) + ExceptionAddress(8) + NumberParameters(4) + pad(4) + ExceptionInformation[15](60) = 100
  $excTid = [BitConverter]::ToUInt32($raw, 0)
  $code = [BitConverter]::ToUInt32($raw, 4)
  $flags = [BitConverter]::ToUInt32($raw, 8)
  $rec = [BitConverter]::ToUInt64($raw, 12)
  $addr = [BitConverter]::ToUInt64($raw, 20)
  $npar = [BitConverter]::ToUInt32($raw, 28)
  $info = @()
  for ($j = 0; $j -lt $npar; $j++) { $info += ("0x{0:X8}" -f [BitConverter]::ToUInt32($raw, 36 + $j * 4)) }
  "exception: thread=$excTid code=0x{0:X8} address=0x{1:X8} npar=$npar params=[{2}] streamSize={3}" -f $code, $addr, ($info -join ' '), $s.Size
  # if the stream carries a context beyond the 100-byte header, hexdump the next 100 bytes
  if ($s.Size -gt 100) {
    "raw after header (first 96 bytes):"
    for ($o = 100; $o -lt [Math]::Min($s.Size, 196); $o += 16) {
      $hex = ''
      for ($j = 0; $j -lt 16 -and $o + $j -lt $s.Size; $j++) { $hex += ('{0:X2} ' -f $raw[$o + $j]) }
      Write-Output ("    +{0:X4}: {1}" -f ($o - 100), $hex)
    }
  }
} else {
  "exception: (no exception stream)"
}

# --- threads (type 2): find exception thread, dump context + stack ---
if ($streams.ContainsKey(2)) {
  $s = $streams[2]
  $fs.Position = $s.Rva
  $nt = $br.ReadUInt32()
  "threads: $nt"
  for ($i = 0; $i -lt $nt; $i++) {
    $entryStart = $fs.Position
    $tid = $br.ReadUInt32()
    $suspend = $br.ReadUInt32()
    $pclass = $br.ReadUInt32()
    $prio = $br.ReadUInt32()
    $teb = $br.ReadUInt64()
    # CONTEXT x86 (720 bytes): EIP at +188, ESP at +168, EBP at +164 (context starts at entry+24)
    $ctxStart = $entryStart + 24
    $fs.Position = $ctxStart + 188
    $eip = $br.ReadUInt32()
    $fs.Position = $ctxStart + 168
    $esp = $br.ReadUInt32()
    $fs.Position = $ctxStart + 164
    $ebp = $br.ReadUInt32()
    # stack descriptor
    $fs.Position = $ctxStart + 720
    $stackSize = $br.ReadUInt32()
    $stackRva = $br.ReadUInt32()
    $tmSize = $br.ReadUInt32()
    $tmRva = $br.ReadUInt32()
    $isExc = ''
    if ($excTid -ne $null -and $tid -eq $excTid) { $isExc = '  <-- EXCEPTION THREAD' }
    "  tid=$tid eip=0x{0:X8} esp=0x{1:X8} ebp=0x{2:X8} stack={3}B @{4:X8}{5}" -f $eip, $esp, $ebp, $stackSize, $stackRva, $isExc
    if ($excTid -ne $null -and $tid -eq $excTid -and $stackRva -gt 0 -and $stackSize -gt 0) {
      # find game module
      $gm = $mods | Where-Object { $_.Name -match 'Generals\.exe' } | Select-Object -First 1
      if ($gm) {
        $fs.Position = $stackRva
        $stackBytes = $br.ReadBytes($stackSize)
        $hits = @()
        for ($o = 0; $o + 4 -le $stackSize; $o += 4) {
          $v = [BitConverter]::ToUInt32($stackBytes, $o)
          if ($v -ge $gm.Base -and $v -lt ($gm.Base + $gm.Size)) {
            $hits += [pscustomobject]@{ Off = $o; Val = $v; Offset = $v - $gm.Base }
          }
        }
        "  stack scan vs Generals.exe (0x{0:X8}, len 0x{1:X8}): {2} in-module dwords" -f $gm.Base, $gm.Size, $hits.Count
        $hits | Select-Object -First 60 | ForEach-Object { "    stack+0x{0:X5}  val=0x{1:X8}  off=0x{2:X8}" -f $_.Off, $_.Val, $_.Offset }
      } else {
        "  (Generals.exe module not found in list)"
      }
    }
  }
}
$fs.Close()
