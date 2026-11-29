# RepackBig.ps1 - replace named entries inside a .big without reordering the rest.
# Reads the source big, writes a new big with the same entries but selected paths
# replaced by files from -OverlayDir (paths relative to OverlayDir, backslashes).
param(
  [Parameter(Mandatory=$true)][string]$InBig,
  [Parameter(Mandatory=$true)][string]$OutBig,
  [Parameter(Mandatory=$true)][string]$OverlayDir
)
$ErrorActionPreference = 'Stop'

$src = [System.IO.File]::ReadAllBytes($InBig)
function BE32([byte[]]$a, [int]$i) {
  [uint32](([uint32]$a[$i] -shl 24) -bor ([uint32]$a[$i+1] -shl 16) -bor ([uint32]$a[$i+2] -shl 8) -bor [uint32]$a[$i+3])
}
function BE32b([uint32]$v) {
  [byte[]]([byte](($v -shr 24) -band 0xFF),[byte](($v -shr 16) -band 0xFF),[byte](($v -shr 8) -band 0xFF),[byte]($v -band 0xFF))
}

$numFiles = [int](BE32 $src 8)
$entries = New-Object System.Collections.Generic.List[object]
$i = 16
for ($k = 0; $k -lt $numFiles; $k++) {
  $off = [int](BE32 $src $i); $sz = [int](BE32 $src ($i+4)); $i += 8
  $j = $i; while ($src[$j] -ne 0) { $j++ }
  $path = [System.Text.Encoding]::ASCII.GetString($src, $i, $j-$i)
  $i = $j + 1
  $entries.Add([pscustomobject]@{ Path=$path; Off=$off; Size=$sz })
}

# overlay files keyed by lowercase rel path
$ovRoot = $OverlayDir.TrimEnd('\')
$ov = @{}
if (Test-Path $ovRoot) {
  foreach ($f in (Get-ChildItem $ovRoot -Recurse -File)) {
    $rel = $f.FullName.Substring($ovRoot.Length+1) -replace '/', '\'
    $ov[$rel.ToLower()] = [System.IO.File]::ReadAllBytes($f.FullName)
  }
}
"overlay files: $($ov.Count)"

# build data blobs
$blobs = New-Object System.Collections.Generic.List[byte[]]
$names = New-Object System.Collections.Generic.List[byte[]]
$replaced = 0
foreach ($e in $entries) {
  $data = $null
  if ($ov.ContainsKey($e.Path.ToLower())) { $data = $ov[$e.Path.ToLower()]; $replaced++ }
  else { $data = New-Object byte[] $e.Size; [Array]::Copy($src, $e.Off, $data, 0, $e.Size) }
  $blobs.Add($data)
  $names.Add([System.Text.Encoding]::ASCII.GetBytes($e.Path + [char]0))
}
"replaced: $replaced of $numFiles"

# index size
$indexSize = 0
foreach ($n in $names) { $indexSize += 8 + $n.Length }
$dataStart = 16 + $indexSize

# lay out
$ms = New-Object System.IO.MemoryStream
$bw = New-Object System.IO.BinaryWriter($ms)
$bw.Write([System.Text.Encoding]::ASCII.GetBytes("BIGF"))
$bw.Write([uint32]0)          # total size placeholder (LE)
$bw.Write((BE32b ([uint32]$numFiles)))
$bw.Write((BE32b ([uint32]$dataStart)))
$cursor = $dataStart
for ($k=0; $k -lt $numFiles; $k++) {
  $bw.Write((BE32b ([uint32]$cursor)))
  $bw.Write((BE32b ([uint32]$blobs[$k].Length)))
  $bw.Write($names[$k])
  $cursor += $blobs[$k].Length
}
foreach ($bl in $blobs) { $bw.Write($bl) }
$bw.Flush()
$total = $ms.Length
$bytes = $ms.ToArray()
$bw.Dispose()

# patch total size (little-endian at offset 4)
$ts = [BitConverter]::GetBytes([uint32]$total)
[Array]::Copy($ts, 0, $bytes, 4, 4)
[System.IO.File]::WriteAllBytes($OutBig, $bytes)
"wrote $OutBig  bytes=$total entries=$numFiles dataStart=$dataStart"

# verify by re-reading
$chk = [System.IO.File]::ReadAllBytes($OutBig)
$n2 = [int](BE32 $chk 8)
$ok = 0; $bad = 0
$ii = 16
for ($k=0; $k -lt $n2; $k++) {
  $o = [int](BE32 $chk $ii); $s = [int](BE32 $chk ($ii+4)); $ii += 8
  $jj = $ii; while ($chk[$jj] -ne 0) { $jj++ }; $ii = $jj+1
  if ($o + $s -le $chk.Length) { $ok++ } else { $bad++; "$($entries[$k].Path) BAD off=$o sz=$s" }
}
"verify: $ok ok, $bad bad"
