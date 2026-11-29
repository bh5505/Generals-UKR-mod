# Parse-MiniDump.ps1 - extract the exception record + module list from a MDMP minidump
# and resolve the faulting address to module+offset. No debugger needed.
# Format: https://learn.microsoft.com/windows/win32/api/minidumpapiset/
param([Parameter(Mandatory=$true)][string]$Path)

$fs = [System.IO.File]::OpenRead($Path)
$br = New-Object System.IO.BinaryReader($fs)

$sig  = [System.Text.Encoding]::ASCII.GetString($br.ReadBytes(4))     # MDMP
$ver  = $br.ReadUInt32()
$num  = $br.ReadUInt32()   # NumberOfStreams
$rva  = $br.ReadUInt32()   # StreamDirectoryRva
$chk  = $br.ReadUInt32()
$ts   = $br.ReadUInt32()
$flags= $br.ReadUInt64()

"file    : $(Split-Path $Path -Leaf)"
"streams : $num"

$dirs = @()
$fs.Position = $rva
for ($i = 0; $i -lt $num; $i++) {
  $dirs += @{ Type = $br.ReadUInt32(); Size = $br.ReadUInt32(); Rva = $br.ReadUInt32() }
}

$modules = @()
$exception = $null
$threads = @()

foreach ($d in $dirs) {
  switch ($d.Type) {
    4 { # ModuleListStream
      $fs.Position = $d.Rva
      $count = $br.ReadUInt32()
      for ($i = 0; $i -lt $count; $i++) {
        $base = $br.ReadUInt64()
        $size = $br.ReadUInt32()
        $chk2 = $br.ReadUInt32()
        $ts2  = $br.ReadUInt32()
        $nameRva = $br.ReadUInt32()
        # remaining in struct: VersionInfo(52) + CvRecord(8) + MiscRecord(8) + Reserved(16) = 84
        $fs.Position += 84
        $pos = $fs.Position
        $fs.Position = $nameRva
        $len = $br.ReadUInt32()
        $name = [System.Text.Encoding]::Unicode.GetString($br.ReadBytes($len))
        $fs.Position = $pos
        $modules += @{ Base = $base; Size = $size; Name = $name }
      }
    }
    6 { # ExceptionStream
      $fs.Position = $d.Rva
      $tid = $br.ReadUInt32()
      $null = $br.ReadUInt32() # alignment
      # EXCEPTION_RECORD: DWORD ExceptionCode; DWORD ExceptionFlags; ULONG64 ExceptionRecord; ULONG64 ExceptionAddress; DWORD NumberParameters; ULONG64 ExceptionInformation[15]
      $code = $br.ReadUInt32()
      $flg  = $br.ReadUInt32()
      $rec  = $br.ReadUInt64()
      $addr = $br.ReadUInt64()
      $nparam = $br.ReadUInt32()
      $params = @()
      for ($i = 0; $i -lt 15; $i++) { $params += $br.ReadUInt64() }
      $exception = @{ ThreadId = $tid; Code = $code; Address = $addr; Params = $params[0..([Math]::Max(0,$nparam-1))] }
    }
    3 { $threads += @{ Type = 3; Rva = $d.Rva; Size = $d.Size } }
  }
}

''
'=== modules (image ranges) ==='
$modules | ForEach-Object { '   {0,-16} 0x{1:X12} +0x{2:X}' -f (Split-Path $_.Name -Leaf), $_.Base, $_.Size }

if ($exception) {
  ''
  '=== exception ==='
  '   thread id : ' + $exception.ThreadId
  '   code      : 0x{0:X8}' -f $exception.Code
  $codeName = switch ($exception.Code) {
    0xC0000005 { 'ACCESS_VIOLATION' }
    0xC0000094 { 'INT_DIVIDE_BY_ZERO' }
    0xC00000FD { 'STACK_OVERFLOW' }
    0xE06D7363 { 'C++ EXCEPTION (throw)' }
    0x80000003 { 'BREAKPOINT' }
    default { 'unknown' }
  }
  '   meaning   : ' + $codeName
  '   address   : 0x{0:X}' -f $exception.Address
  if ($exception.Code -eq 0x80000003) { '   note      : DebugBreak - the game crash handler wrote this dump; the original fault is in the thread stacks' }
  if ($exception.Code -eq 0xC0000005 -and $exception.Params.Count -ge 2) {
    '   violation : ' + $(if ($exception.Params[0] -eq 0) { 'READ' } elseif ($exception.Params[0] -eq 1) { 'WRITE' } else { 'DEP' }) + ' at 0x{0:X}' -f $exception.Params[1]
    foreach ($m in $modules) {
      if ($exception.Params[1] -ge $m.Base -and $exception.Params[1] -lt ($m.Base + $m.Size)) {
        '   FAULT ADDR: {0} +0x{1:X}' -f (Split-Path $m.Name -Leaf), ($exception.Params[1] - $m.Base)
      }
    }
  }
  foreach ($m in $modules) {
    if ($exception.Address -ge $m.Base -and $exception.Address -lt ($m.Base + $m.Size)) {
      '   FAULTING  : {0} +0x{1:X}' -f (Split-Path $m.Name -Leaf), ($exception.Address - $m.Base)
    }
  }
}
$fs.Close()
