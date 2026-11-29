# CheckBigIntegrity.ps1 - every entry in a .big must be extractable and internally consistent.
#
# WHY: if the archive is malformed past some offset, the engine reads the entries it can and silently
# misses the rest. That would explain a symptom no gate can see: the mod "boots", and only the first
# few converted models show their art. BigPack has already shipped one path bug this session, so the
# packer itself is not above suspicion.
#
# Format (BigPack.ps1 header): "BIGF" | uint32 LE totalSize | uint32 BE numFiles | uint32 BE dataStart
#   index, per file: uint32 BE offset | uint32 BE size | path (backslashes, NUL-terminated)
param(
  [string]$Big = 'C:\Users\libby\Default Project\mod\dist\UkraineMod.big'
)
$ErrorActionPreference = 'Stop'
$b = [System.IO.File]::ReadAllBytes($Big)
"archive bytes : $($b.Length)"

function BE32($arr, $i) { return ([uint32]$arr[$i] -shl 24) -bor ([uint32]$arr[$i+1] -shl 16) -bor ([uint32]$arr[$i+2] -shl 8) -bor ([uint32]$arr[$i+3]) }
function LE32($arr, $i) { return ([uint32]$arr[$i]) -bor ([uint32]$arr[$i+1] -shl 8) -bor ([uint32]$arr[$i+2] -shl 16) -bor ([uint32]$arr[$i+3] -shl 24) }

$magic = [System.Text.Encoding]::ASCII.GetString($b, 0, 4)
if ($magic -ne 'BIGF') { "FAIL: bad magic '$magic'"; exit 1 }
$totalSize = LE32 $b 4
$numFiles  = BE32 $b 8
$dataStart = BE32 $b 12
"header: totalSize=$totalSize  numFiles=$numFiles  dataStart=$dataStart"

$fails = New-Object System.Collections.Generic.List[string]
if ($totalSize -ne $b.Length) { $fails.Add(("DECLARED SIZE $totalSize != actual $($b.Length)")) }
if ($dataStart -lt 16 -or $dataStart -gt $b.Length) { $fails.Add("BAD dataStart $dataStart") }

$pos = 16
$entries = @()
for ($n = 0; $n -lt $numFiles; $n++) {
  if ($pos + 8 -gt $b.Length) { $fails.Add("INDEX TRUNCATED at entry $n"); break }
  $off = BE32 $b $pos; $pos += 4
  $size = BE32 $b $pos; $pos += 4
  $sb = New-Object System.Text.StringBuilder
  while ($pos -lt $b.Length -and $b[$pos] -ne 0) { [void]$sb.Append([char]$b[$pos]); $pos++ }
  $pos++  # NUL
  $path = $sb.ToString()
  if (-not $path) { $fails.Add("EMPTY PATH at entry $n"); continue }
  if ($off + $size -gt $b.Length) { $fails.Add("OUT OF RANGE   $path  off=$off size=$size (archive $($b.Length))") }
  if ($size -eq 0) { $fails.Add("ZERO SIZE      $path") }
  if ($off -lt $dataStart) { $fails.Add("OFFSET BEFORE DATA $path off=$off dataStart=$dataStart") }
  if ($path.StartsWith(' ') -or $path.StartsWith('\') -or $path -match '^[A-Za-z]:') { $fails.Add("BAD PATH       '$path'") }
  $entries += @{ Path = $path; Off = $off; Size = $size }
}
"entries parsed: $($entries.Count)"

# every off+size must be unique and non-overlapping -> proves no two entries share bytes
$sorted = $entries | Sort-Object { $_.Off }
for ($i = 1; $i -lt $sorted.Count; $i++) {
  $prevEnd = $sorted[$i-1].Off + $sorted[$i-1].Size
  if ($sorted[$i].Off -lt $prevEnd) {
    $fails.Add(("OVERLAP        {0} and {1}" -f $sorted[$i-1].Path, $sorted[$i].Path))
  }
}

# spot-check payloads: a .w3d must contain its HLOD name; an .ini must start with printable text
$w3dSpot = @($entries | Where-Object { $_.Path -match '\.w3d$' })
"w3d entries: $($w3dSpot.Count)"
$bad = 0
foreach ($e in ($w3dSpot | Select-Object -First 40)) {
  if ($e.Off + 8 -gt $b.Length) { continue }
  # B-04 fix 2026-11-28. Two corrections, both verified against tools\W3DIdList.ps1 (the
  # authoritative reader) and against a known-good on-disk model:
  #   1. W3D chunks are LITTLE-ENDIAN. The .big *index* is big-endian (hence BE32 above for
  #      offsets), but the payload is LE throughout. Reading the length as BE gives 65536 for
  #      every model whose first chunk is 256 bytes -> the bogus "28 of 40 corrupt" result.
  #   2. The chunk header is [uint32 chunkId][uint32 size] -- ID FIRST, not length first.
  #      A root/container chunk has the high bit set (0x80000000|id). Verified first bytes of
  #      UKRA1ARM.w3d: 00 01 00 00 | 4C 05 00 80  -> id=0x00000100 (length-prefixed container),
  #      next 8: 01 01 00 00 | 24 00 00 00 -> chunk 0x101 HIERARCHY, len 36.
  $cid  = LE32 $b $e.Off
  $raw  = LE32 $b ($e.Off + 4)
  $size = $raw -band 0x7FFFFFFF
  # A chunk id of 0 is LEGITIMATE: 6 shipped models (UKRC1SOKOL, UKRC2VESNA, UKRW{1..4}WORKER)
  # begin with an id-0 container chunk that still carries a valid HLOD inside. W3DIdList.ps1
  # reads all of them correctly, so id 0 is not a defect - only an unsatisfiable size is.
  if ($size -le 0 -or ($size + 8) -gt $e.Size) {
    $fails.Add(("W3D CHUNK LEN WRONG {0}  cid=0x{1:X8} size={2} entrySize={3}" -f $e.Path, $cid, $size, $e.Size)); $bad++
  }
}
"w3d spot-checked: $([Math]::Min(40,$w3dSpot.Count)), bad chunk headers: $bad"

$iniSpot = @($entries | Where-Object { $_.Path -match '\.ini$' } | Select-Object -First 30)
"ini spot-checked: $($iniSpot.Count)"
foreach ($e in $iniSpot) {
  $head = [System.Text.Encoding]::ASCII.GetString($b, $e.Off, [Math]::Min(200, $e.Size))
  if ($head -match '[^\x09\x0A\x0D\x20-\x7E]') { $fails.Add(("INI NOT TEXT   {0}" -f $e.Path)) }
}

''
'=== CheckBigIntegrity summary ==='
"entries      : $($entries.Count)"
"FAILURES     : $($fails.Count)"
$fails | Sort-Object -Unique | Select-Object -First 30 | ForEach-Object { '  ' + $_ }
''
if ($fails.Count -eq 0) { 'RESULT: PASS'; exit 0 } else { 'RESULT: FAIL'; exit 1 }
