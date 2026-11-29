# PdbCheck.ps1 - does generalszh.pdb actually match Generals.exe?
# If the PDB is stale, every symbol lookup silently fails and debugger-based
# diagnosis is worthless. This verifies the CodeView RSDS GUID/age in the exe's
# debug directory against the PDB's own GUID/age.
param(
  [string]$Exe = 'C:\Program Files\EA Games\Command and Conquer Generals Zero Hour\Command and Conquer Generals Zero Hour\Generals.exe',
  [string]$Pdb = 'C:\Program Files\EA Games\Command and Conquer Generals Zero Hour\Command and Conquer Generals Zero Hour\generalszh.pdb'
)
$ErrorActionPreference = 'Stop'
$b = [IO.File]::ReadAllBytes($Exe)
$pe = [BitConverter]::ToInt32($b, 0x3C)
$opt = $pe + 24
$magic = [BitConverter]::ToUInt16($b, $opt)
$ddOff = $opt + $(if ($magic -eq 0x10B) { 96 } else { 112 })
$dbgRva = [BitConverter]::ToInt32($b, $ddOff + 6 * 8)
$dbgSize = [BitConverter]::ToInt32($b, $ddOff + 6 * 8 + 4)
"exeSize=$($b.Length) pe=0x$($pe.ToString('X')) optMagic=0x$($magic.ToString('X')) dbgRva=0x$($dbgRva.ToString('X')) dbgSize=$dbgSize"

# section table -> RVA to file offset
$nSec = [BitConverter]::ToUInt16($b, $pe + 6)
$optSize = [BitConverter]::ToUInt16($b, $pe + 20)
$secOff = $pe + 24 + $optSize
function RvaToOff([int]$rva) {
  for ($i = 0; $i -lt $nSec; $i++) {
    $o = $secOff + $i * 40
    $vsize = [BitConverter]::ToInt32($b, $o + 8)
    $vaddr = [BitConverter]::ToInt32($b, $o + 12)
    $rsize = [BitConverter]::ToInt32($b, $o + 16)
    $roff = [BitConverter]::ToInt32($b, $o + 20)
    if ($rva -ge $vaddr -and $rva -lt ($vaddr + [Math]::Max($vsize, $rsize))) { return $roff + ($rva - $vaddr) }
  }
  return -1
}
$foff = RvaToOff $dbgRva
"debugDirFileOffset=0x$($foff.ToString('X'))"
$nEntries = [Math]::Floor($dbgSize / 28)
for ($e = 0; $e -lt $nEntries; $e++) {
  $o = $foff + $e * 28
  $type = [BitConverter]::ToInt32($b, $o + 12)
  $sz = [BitConverter]::ToInt32($b, $o + 16)
  $addr = [BitConverter]::ToInt32($b, $o + 20)
  $ptr = [BitConverter]::ToInt32($b, $o + 24)
  if ($type -eq 2) {
    $sig = [Text.Encoding]::ASCII.GetString($b, $ptr, 4)
    $guid = [BitConverter]::ToInt32($b, $ptr + 4)
    $guid2 = [BitConverter]::ToInt16($b, $ptr + 8)
    $guid3 = [BitConverter]::ToInt16($b, $ptr + 10)
    $guidBytes = $b[($ptr + 12)..($ptr + 19)]
    $age = [BitConverter]::ToInt32($b, $ptr + 20)
    $pdbPath = [Text.Encoding]::ASCII.GetString($b, $ptr + 24, $sz - 24).TrimEnd([char]0)
    "CV sig=$sig guid=$($guid.ToString('X8'))-... age=$age"
    "CV pdbPath=$pdbPath"
  }
}

# ---- PDB header ----
$p = [IO.File]::ReadAllBytes($Pdb)
$pm = [Text.Encoding]::ASCII.GetString($p, 0, 32)
"pdbMagic=$($pm.Substring(0,24).TrimEnd([char]0))"
$pdbAge = [BitConverter]::ToInt32($p, 8)
"pdbAge=$pdbAge"
$pdbGuid = $p[12..27]
"pdbGuid=$((($pdbGuid | ForEach-Object { '{0:X2}' -f $_ }) -join ''))"
