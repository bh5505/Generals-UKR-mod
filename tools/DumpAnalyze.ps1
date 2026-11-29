# DumpAnalyze.ps1 - correct MDMP (minidump) reader for the Generals release crash dumps.
#
# The pre-existing tools (MinidumpScan.ps1, ParseDump.ps1) use wrong stream numbers and wrong
# x86 CONTEXT offsets, so their output is meaningless. This one follows the documented layout:
#
#   Header (32B):  sig 'MDMP' | ver | NumStreams | StreamDirRva | ...
#   Directory(12B): StreamType | DataSize | Rva
#   StreamType: 3 ThreadList | 4 ModuleList | 5 MemoryList | 6 Exception | 7 SystemInfo | 9 Memory64List
#
#   MINIDUMP_EXCEPTION_STREAM (120B): ThreadId(4) pad(4)
#       ExceptionRecord: Code(4) Flags(4) Record(8) Address(8) NumParams(4) pad(4) Info[15](60)
#       ThreadContext: DataSize(4) Rva(4)
#   MINIDUMP_MODULE (108B on x86): Base(8) Size(4) CheckSum(4) TimeDateStamp(4) NameRva(4)
#       VersionInfo(52) CvRec(8) MiscRec(8) Reserved0(8) Reserved1(8)
#   MINIDUMP_THREAD (48B): Id(4) Suspend(4) PriorityClass(4) Priority(4) Teb(8)
#       Stack(StartOfMemoryRange(8), DataSize(4), Rva(4)) ThreadContext(8)
#
#   x86 CONTEXT (716B): EBP +180, EIP +184, ESP +196
param(
  [Parameter(Mandatory=$true)][string]$Dmp,
  [int]$StackDwords = 400,
  [string[]]$Grep = @(),
  [switch]$Strings
)
$ErrorActionPreference = 'Stop'
$fs = [System.IO.File]::OpenRead($Dmp)
$br = New-Object System.IO.BinaryReader($fs)
$fileLen = $fs.Length

function U32([int64]$off) { $fs.Position = $off; $br.ReadUInt32() }
function I32([int64]$off) { $fs.Position = $off; $br.ReadInt32() }
function U64([int64]$off) { $fs.Position = $off; $br.ReadUInt64() }

$fs.Position = 0
$sig = $br.ReadUInt32()
if ($sig -ne 0x504D444D) { throw ("not a minidump: sig=0x{0:X8}" -f $sig) }
$ver = $br.ReadUInt32(); $nStreams = $br.ReadUInt32(); $dirRva = $br.ReadUInt32()
"Dump    : $(Split-Path $Dmp -Leaf)  ($([math]::Round($fileLen/1MB,1)) MB)"
"streams : $nStreams  dir=0x$('{0:X}' -f $dirRva)"

$streams = @{}
for ($i = 0; $i -lt $nStreams; $i++) {
  $o = $dirRva + $i*12
  $t = U32 $o; $sz = U32 ($o+4); $rva = U32 ($o+8)
  if ($t -ne 0) { $streams[[int]$t] = @{ Size = $sz; Rva = $rva } }
}
$names = @{3='ThreadList';4='ModuleList';5='MemoryList';6='Exception';7='SystemInfo';9='Memory64List';15='MiscInfo';16='MemoryInfoList'}
"types   : " + (($streams.Keys | Sort-Object | ForEach-Object { "$_(=$($names[$_]))" }) -join ', ')

# ---------- SystemInfo (7): 0=ProcessorArch it's VersionInfo, then ProcessorArchitecture at +8 ----------
$arch = '?'
if ($streams[7]) { $arch = "arch=$((U32 ($streams[7].Rva + 8)))" }
"system  : $arch"

# ---------- Modules (4) ----------
$mods = @()
if ($streams[4]) {
  $r = $streams[4].Rva
  $n = U32 $r
  for ($i = 0; $i -lt $n; $i++) {
    $mo = $r + 4 + $i*108
    $base = U64 $mo
    $size = U32 ($mo+8)
    $nameRva = U32 ($mo+20)
    # MINIDUMP_STRING = ULONG32 LengthInBytes, then UTF-16 chars (no terminator required)
    $fs.Position = $nameRva
    $lenB = $br.ReadUInt32()
    $name = ''
    if ($lenB -gt 0 -and $lenB -lt 4096) {
      $bytes = $br.ReadBytes([int]$lenB)
      $name = [System.Text.Encoding]::Unicode.GetString($bytes).TrimEnd([char]0)
    }
    $mods += [pscustomobject]@{ Base = [uint32]$base; Size = $size; Name = $name }
  }
}
"modules : $($mods.Count)"
$exeMod = $mods | Where-Object { $_.Name -match 'Generals\.exe$' } | Select-Object -First 1
if ($exeMod) { "  Generals.exe base=0x{0:X8} size=0x{1:X8}" -f $exeMod.Base, $exeMod.Size }

function Resolve-Addr([uint64]$a) {
  $m = $mods | Where-Object { $a -ge $_.Base -and $a -lt ($_.Base + $_.Size) } | Select-Object -First 1
  if ($m) { return ("{0}+0x{1:X}" -f (Split-Path $m.Name -Leaf), ($a - $m.Base)) }
  return $null
}

# ---------- Exception (6) ----------
$excTid = $null; $excAddr = $null; $ctxRva = $null
if ($streams[6]) {
  $r = $streams[6].Rva
  $excTid = U32 $r
  $code = U32 ($r+8)
  $flags = U32 ($r+12)
  $excAddr = U64 ($r+24)
  $npar = U32 ($r+32)
  $params = @()
  for ($j = 0; $j -lt [Math]::Min($npar, 8); $j++) { $params += ('0x{0:X8}' -f (U32 ($r + 40 + $j*4))) }
  $cs = U32 ($r + 104); $ctxRva = U32 ($r + 108)
  ''
  '=== EXCEPTION ==='
  "  thread   : $excTid"
  "  code     : 0x{0:X8}" -f $code
  "  flags    : 0x{0:X8}" -f $flags
  "  address  : 0x{0:X8}   -> {1}" -f $excAddr, (Resolve-Addr $excAddr)
  if ($npar -gt 0) { "  params   : $($params -join ' ')" }
  $codeName = switch ($code) {
    0x80000003 { 'BREAKPOINT (int3 -- a DEBUG_CRASH/assert trap)' }
    0xC0000005 { 'ACCESS_VIOLATION' }
    0xC000001D { 'ILLEGAL_INSTRUCTION' }
    0xC0000094 { 'INTEGER_DIVIDE_BY_ZERO' }
    0xE06D7363 { 'C++ EXCEPTION (thrown with /EHsc)' }
    0xC00000FD { 'STACK_OVERFLOW' }
    0x80000002 { 'DATATYPE_MISALIGNMENT' }
    default { '' }
  }
  if ($codeName) { "  meaning  : $codeName" }
}

# ---------- Threads (3): context + stack ----------
$threads = @()
if ($streams[3]) {
  $r = $streams[3].Rva
  $n = U32 $r
  for ($i = 0; $i -lt $n; $i++) {
    # MINIDUMP_THREAD (48B): Id(4) Suspend(4) PriorityClass(4) Priority(4) Teb(8)
    #   Stack: StartOfMemoryRange(8) DataSize(4) Rva(4)   [offsets 24,32,36]
    #   ThreadContext: DataSize(4) Rva(4)                  [offsets 40,44]
    $to = $r + 4 + $i*48
    $tid = U32 $to
    $stackStart = U64 ($to+24)
    $stackSize = U32 ($to+32)
    $stackRva = U32 ($to+36)
    $ctxSize = U32 ($to+40); $tcRva = U32 ($to+44)
    $threads += [pscustomobject]@{ Tid=$tid; StackStart=$stackStart; StackSize=$stackSize; StackRva=$stackRva; CtxRva=$tcRva }
  }
}
"threads : $($threads.Count)"

$et = $threads | Where-Object { $_.Tid -eq $excTid } | Select-Object -First 1

if ($et -and $et.CtxRva -gt 0) {
  $c = $et.CtxRva
  # x86 CONTEXT layout (716B): Edi+156 Esi+160 Ebx+164 Edx+168 Ecx+172 Eax+176
  #                            Ebp+180 Eip+184 SegCs+188 EFlags+192 Esp+196
  $ebp = U32 ($c + 180); $eip = U32 ($c + 184); $esp = U32 ($c + 196)
  $eax = U32 ($c + 176); $ebx = U32 ($c + 164); $ecx = U32 ($c + 172); $edx = U32 ($c + 168)
  $esi = U32 ($c + 160); $edi = U32 ($c + 156)
  ''
  '=== CRASHING THREAD CONTEXT ==='
  "  EIP=0x{0:X8}  -> {1}" -f $eip, (Resolve-Addr $eip)
  "  ESP=0x{0:X8}  EBP=0x{1:X8}" -f $esp, $ebp
  "  EAX=0x{0:X8}  EBX=0x{1:X8}  ECX=0x{2:X8}  EDX=0x{3:X8}  ESI=0x{4:X8}  EDI=0x{5:X8}" -f $eax,$ebx,$ecx,$edx,$esi,$edi

  # Return-address chain via EBP frames
  ''
  '=== FRAME CHAIN (EBP walk) ==='
  $fp = $ebp; $depth = 0
  $stackLo = $et.StackStart; $stackHi = $et.StackStart + $et.StackSize
  while ($fp -ge $stackLo -and $fp -lt $stackHi -and $depth -lt 40) {
    $off = $et.StackRva + [int64]($fp - $stackLo)
    if ($off + 8 -gt $fileLen) { break }
    $ret = U32 $off
    $prev = U32 ($off + 4)
    if ($ret -eq 0) { break }
    "{0,2}. frame 0x{1:X8}  ret=0x{2:X8}  {3}" -f $depth, $fp, $ret, (Resolve-Addr $ret)
    if ($prev -le $fp) { break }
    $fp = $prev; $depth++
  }

  # Raw stack scan: every dword that lands inside a module
  ''
  "=== STACK SCAN (first $StackDwords dwords from ESP, module-resolved) ==="
  $so = $et.StackRva + [int64]($esp - $stackLo)
  for ($j = 0; $j -lt $StackDwords; $j++) {
    $fo = $so + $j*4
    if ($fo + 4 -gt $fileLen) { break }
    $v = U32 $fo
    if ($v -lt 0x10000) { continue }
    $rs = Resolve-Addr $v
    if ($rs) { "  +0x{0:X4}: 0x{1:X8}  {2}" -f ($j*4), $v, $rs }
  }
}

# ---------- String grep over the whole dumped image ----------
if ($Grep.Count -gt 0 -or $Strings) {
  ''
  '=== STRING SEARCH ==='
  # Stream the whole file in 8 MB windows, searching ASCII and UTF-16LE needles.
  $pat = @($Grep | Where-Object { $_ })
  if ($Strings) { $pat += @('ukraine', 'ASSET ERROR', 'you must specify', 'Model name', 'INI', '.w3d', '.tga') }
  $enc = [System.Text.Encoding]::ASCII
  $win = 8MB
  $buf = New-Object byte[] ($win + 4096)
  $pos = 0
  $hits = @{}
  while ($pos -lt $fileLen) {
    $fs.Position = $pos
    $want = [int][Math]::Min($win + 4096, $fileLen - $pos)
    $read = $fs.Read($buf, 0, $want)
    if ($read -le 0) { break }
    $text = $enc.GetString($buf, 0, $read)
    $textU = [System.Text.Encoding]::Unicode.GetString($buf, 0, $read - ($read % 2))
    foreach ($p in $pat) {
      foreach ($pair in @(@($text,'A'), @($textU,'W'))) {
        $hay = $pair[0]; $tag = $pair[1]
        if ($tag -eq 'W') {
          if ($hay.IndexOf($p, [StringComparison]::OrdinalIgnoreCase) -ge 0) {
            $k = "$tag|$p"
            if (-not $hits.ContainsKey($k)) {
              $i = $hay.IndexOf($p, [StringComparison]::OrdinalIgnoreCase)
              $s = [Math]::Max(0, $i - 60); $len = [Math]::Min(200, $hay.Length - $s)
              $ctx = ($hay.Substring($s, $len) -replace '[^\x20-\x7E]', '.')
              $hits[$k] = "  [W @~0x{0:X}] {1}" -f ($pos + $i*2), $ctx
            }
          }
        } else {
          if ($hay.IndexOf($p, [StringComparison]::OrdinalIgnoreCase) -ge 0) {
            $k = "$tag|$p"
            if (-not $hits.ContainsKey($k)) {
              $i = $hay.IndexOf($p, [StringComparison]::OrdinalIgnoreCase)
              $s = [Math]::Max(0, $i - 60); $len = [Math]::Min(200, $hay.Length - $s)
              $ctx = ($hay.Substring($s, $len) -replace '[^\x20-\x7E]', '.')
              $hits[$k] = "  [A @~0x{0:X}] {1}" -f ($pos + $i), $ctx
            }
          }
        }
      }
    }
    if ($read -lt $want) { break }
    $pos += $win
  }
  if ($hits.Count -eq 0) { '  (no matches)' }
  else { $hits.GetEnumerator() | Sort-Object Name | ForEach-Object { $_.Value } }
}

$fs.Close()
