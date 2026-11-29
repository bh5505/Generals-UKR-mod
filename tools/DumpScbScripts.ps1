# DumpScbScripts.ps1 - generically dump the PlayerScriptsList chunk (id 1) as indented key/value.
#
# WHY: wave production-condition scripts (e.g. _GLA_5TH_WAVE_H) decide whether an AI attack team can
# be built. Before copying a GLA team to a Ukraine owner we must know whether the condition tests
# something GLA-SPECIFIC (a GLA object, upgrade or science) or something side-agnostic (money, timers,
# unit counts). A GLA-specific test would make the copied team permanently unbuildable.
#
# The CSF/SCB dictionary format: u16 pairCount, then per pair u32 (keyId<<8 | type), value.
# type 0=BOOL(1B) 1=INT(4B) 2=REAL(4B) 3=ASCII(u16 len + bytes) 4=WIDE(u16 chars + 2*chars bytes)
param(
  [string]$Scb  = '',
  [string]$Out  = '',
  [string]$Filter = ''
)
$ErrorActionPreference = 'Stop'
$root = Split-Path $PSScriptRoot -Parent
if (-not $Scb) { $Scb = Join-Path $root 'mod\uk\Data\Scripts\SkirmishScripts.scb' }
if (-not $Out) { $Out = Join-Path $root 'mod\work\scb-scripts-dump.tsv' }

$bytes = [System.IO.File]::ReadAllBytes($Scb)
if ([System.Text.Encoding]::ASCII.GetString($bytes,0,4) -ne 'CkMp') { throw 'not a CkMp file' }

$tocCount = [BitConverter]::ToInt32($bytes,4)
$p = 8
$keyNames = @{}
for ($i=0; $i -lt $tocCount; $i++) {
  $nameLen = $bytes[$p]; $p++
  $name = [System.Text.Encoding]::ASCII.GetString($bytes,$p,$nameLen); $p += $nameLen
  $id = [BitConverter]::ToUInt32($bytes,$p); $p += 4
  $keyNames[$id] = $name
}

# locate chunk 1 (PlayerScriptsList)
$start = -1; $size = -1
while ($p -le $bytes.Length - 10) {
  $cid = [BitConverter]::ToUInt32($bytes,$p)
  $csz = [BitConverter]::ToInt32($bytes,$p+6)
  if ($cid -gt 500 -or $csz -lt 0 -or ($p+10+$csz) -gt $bytes.Length) { throw "malformed chunk at $p" }
  if ($cid -eq 1) { $start = $p+10; $size = $csz; break }
  $p += 10 + $csz
}
if ($start -lt 0) { throw 'PlayerScriptsList (id 1) not found' }

$lines = New-Object System.Collections.Generic.List[string]
$end   = $start + $size
$q     = $start
$depth = 0

function Read-Pairs {
  param([int]$at, [int]$limit)
  $n = [BitConverter]::ToUInt16($bytes,$at); $at += 2
  $out = New-Object System.Collections.Generic.List[object]
  for ($i=0; $i -lt $n; $i++) {
    if ($at + 4 -gt $limit) { throw "pair header overran at $at" }
    $w = [BitConverter]::ToUInt32($bytes,$at); $at += 4
    $kid = $w -shr 8; $ty = $w -band 0xFF
    $val = ''
    switch ($ty) {
      0 { $val = [string][int]$bytes[$at]; $at += 1 }
      1 { $val = [string][BitConverter]::ToInt32($bytes,$at); $at += 4 }
      2 { $val = [string][BitConverter]::ToSingle($bytes,$at); $at += 4 }
      3 { $l = [int][BitConverter]::ToUInt16($bytes,$at); $at += 2
          $val = [System.Text.Encoding]::ASCII.GetString($bytes,$at,$l); $at += $l }
      4 { $l = [int][BitConverter]::ToUInt16($bytes,$at); $at += 2; $at += $l*2; $val = '<wide>' }
      default { throw "unknown value type $ty at $at" }
    }
    if ($at -gt $limit) { throw "value overran at $at" }
    $out.Add([pscustomobject]@{ Key = $(if ($keyNames.ContainsKey($kid)) { $keyNames[$kid] } else { "key$kid" }); Value = $val })
  }
  return @{ Pairs = $out; Next = $at }
}

# Walk the whole chunk as a flat sequence of dicts, recording nesting by counting block-ish dicts.
while ($q -lt $end) {
  $r = Read-Pairs -at $q -limit $end
  $q = $r.Next
  $pairs = $r.Pairs
  if ($pairs.Count -eq 0) { continue }
  $indent = '  ' * [Math]::Min($depth, 8)
  $nameKey = $pairs[0].Key
  $nameVal = $pairs[0].Value
  $rest = @()
  for ($i=1; $i -lt $pairs.Count; $i++) { $rest += ($pairs[$i].Key + '=' + $pairs[$i].Value) }
  $lines.Add($indent + $nameKey + ': ' + $nameVal + $(if ($rest.Count -gt 0) { '   [' + ($rest -join '; ') + ']' } else { '' }))
  if ($nameKey -match 'ScriptList|ScriptGroup|Script$|Condition|OrCondition|ScriptAction') { $depth++ }
  if ($depth -gt 0 -and $nameKey -match 'Action$|Condition$') { $depth-- }
  if ($depth -gt 12) { $depth = 12 }
}

if ($Filter) {
  $lines = $lines | Where-Object { $_ -match $Filter }
}
[System.IO.File]::WriteAllLines($Out, $lines, (New-Object System.Text.UTF8Encoding($false)))
"scanned $size bytes, wrote $($lines.Count) lines -> $Out"
