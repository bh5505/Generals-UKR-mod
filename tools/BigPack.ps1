# BigPack.ps1 - packs/merges .big archives (WW engine format).
# Format: "BIGF" | uint32 LE totalSize | uint32 BE numFiles | uint32 BE dataStart
#         index: per file: uint32 BE offset | uint32 BE size | path (backslashes, NUL-terminated)
#         data: at each offset
#
# Usage:
#  BigPack -OutPath X.big -OverlayDir D            # pack tree D (paths relative to D)
#  BigPack -OutPath X.big -BaseBig B.big -OverlayDir D   # copy B, override/add files from D
param(
  [Parameter(Mandatory=$true)][string]$OutPath,
  [string]$BaseBig,
  [Parameter(Mandatory=$true)][string]$OverlayDir
)
$ErrorActionPreference = 'Stop'

function BE32b([uint32]$v) {
  [byte[]]([byte](($v -shr 24) -band 0xFF), [byte](($v -shr 16) -band 0xFF), [byte](($v -shr 8) -band 0xFF), [byte]($v -band 0xFF))
}
function BE32u($a, $i) {
  [uint32](([uint32]$a[$i] -shl 24) -bor (([uint32]$a[$i+1] -shl 16) -band 0xFFFFFF) -bor (([uint32]$a[$i+2] -shl 8) -band 0xFFFF) -bor ([uint32]$a[$i+3]))
}
function LE32u($a, $i) {
  [uint32](([uint32]$a[$i]) -bor (([uint32]$a[$i+1] -shl 8)) -bor (([uint32]$a[$i+2] -shl 16) -band 0xFFFFFF) -bor (([uint32]$a[$i+3] -shl 24)))
}

# ---- overlay map: in-archive path -> disk file ----
# Resolve to an ABSOLUTE path first. Get-ChildItem always returns absolute FullName,
# but $OverlayDir may be relative (e.g. 'mod\work\foo'). Slicing an absolute path with
# a relative prefix length produced entries like
#   ' Project\mod\work\foo\Art\Textures\x.tga'
# i.e. every in-archive path was garbage, so the engine silently ignored the whole
# overlay and "booted" on the base game. Any tool passing a relative -OverlayDir was
# affected, which invalidated their BOOTED verdicts.
$ovRoot = (Resolve-Path -LiteralPath $OverlayDir).Path.TrimEnd('\')
$overlay = @{}
# EXCLUDE editor/patch residue. Patch-SkirmishScripts.ps1 and CsfEdit.ps1 write '*.bak' backups
# next to their targets; with no filter here those got packed into the shipped archive as a
# second copy of a 2.27 MB binary, and the release gate then saw the tree drift from the pack
# every time a patch tool ran. Residue is never content, so drop it at the source.
$residue = @('*.bak', '*.bak.*', '*.orig', '*.rej', '*~', '*.tmp', '*.log')
foreach ($f in (Get-ChildItem -LiteralPath $ovRoot -Recurse -File -Exclude $residue)) {
  # SECOND guard, and it is the load-bearing one: -Exclude matches only the whole name, and a real
  # residue file here is named 'UkraineAIData.ini.bak-pre-gp-skillset-20261128'. Anchoring the regex at
  # end-of-name (the first version of this line did) does NOT catch that, and the .bak was packed and
  # shipped. Match any '.bak'/'.orig'/... segment followed by a separator or the end.
  if ($f.Name -match '(?i)\.(bak|orig|rej|tmp|log)(\.|-|_|$)') { continue }
  if ($f.Name.EndsWith('~')) { continue }
  $rel = $f.FullName.Substring($ovRoot.Length + 1) -replace '/', '\'
  $overlay[$rel] = $f.FullName
}
Write-Host "Overlay files: $($overlay.Count)"

# ---- ordered entries: [0]=path  [1]=disk file (if overridden)  [2]=base offset  [3]=base size ----
$entries = New-Object 'System.Collections.ArrayList'
$posByPath = @{}
$baseBytes = $null
if ($BaseBig) {
  $baseBytes = [System.IO.File]::ReadAllBytes($BaseBig)
  $n = BE32u $baseBytes 8   # numFiles is big-endian (all index fields are BE; only archiveSize is LE)
  $i = 16
  for ($k = 0; $k -lt $n; $k++) {
    $off = BE32u $baseBytes $i; $sz = BE32u $baseBytes ($i + 4); $i += 8
    $j = $i
    while ($baseBytes[$j] -ne 0) { $j++ }
    $path = [System.Text.Encoding]::ASCII.GetString($baseBytes, $i, $j - $i)
    $i = $j + 1
    $posByPath[$path] = $entries.Count
    [void]$entries.Add(@($path, $null, $off, $sz))
  }
  Write-Host "Base entries: $n"
}
foreach ($p in $overlay.Keys) {
  if ($posByPath.ContainsKey($p)) { $entries[$posByPath[$p]][1] = $overlay[$p] }
  else { $posByPath[$p] = $entries.Count; [void]$entries.Add(@($p, $overlay[$p], $null, $null)) }
}
$n = $entries.Count

# ---- layout (mirrors original writer: dataStartField = idxEnd + 8; files 4-byte aligned) ----
$idxSize = 0
foreach ($e in $entries) { $idxSize += 8 + ([System.Text.Encoding]::ASCII.GetByteCount($e[0]) + 1) }
$dataStart = 16 + $idxSize + 8
$offs = New-Object 'uint32[]' $n
$sizes = New-Object 'uint32[]' $n
$cursor = [uint32](($dataStart + 3) -band 0xFFFFFFFC)   # round UP to 4
for ($k = 0; $k -lt $n; $k++) {
  $e = $entries[$k]
  if ($e[1]) { $sizes[$k] = (Get-Item $e[1]).Length }
  else { $sizes[$k] = [uint32]$e[3] }
  $offs[$k] = $cursor
  $cursor = [uint32]((($cursor + $sizes[$k] + 3) -band 0xFFFFFFFC))
}
$totalSize = [uint32]$cursor

# ---- write ----
$dir = Split-Path $OutPath -Parent
if ($dir -and -not (Test-Path $dir)) { New-Item -ItemType Directory -Path $dir -Force | Out-Null }
$fs = [System.IO.File]::Open($OutPath, 'Create')
$fs.Write([byte[]](66,73,71,70), 0, 4)   # BIGF
$fs.Write([BitConverter]::GetBytes([uint32]$totalSize), 0, 4)   # LE
$fs.Write((BE32b ([uint32]$n)), 0, 4)
$fs.Write((BE32b ([uint32]$dataStart)), 0, 4)
# index
for ($k = 0; $k -lt $n; $k++) {
  $fs.Write((BE32b $offs[$k]), 0, 4)
  $fs.Write((BE32b $sizes[$k]), 0, 4)
  $e = $entries[$k]
  $pn = [System.Text.Encoding]::ASCII.GetBytes($e[0])
  $fs.Write($pn, 0, $pn.Length)
  $fs.WriteByte(0)
}
# data
for ($k = 0; $k -lt $n; $k++) {
  $e = $entries[$k]
  $fs.Seek($offs[$k], 'Begin') | Out-Null
  if ($e[1]) {
    $d = [System.IO.File]::ReadAllBytes($e[1])
    $fs.Write($d, 0, $d.Length)
  } else {
    $d = New-Object byte[] $sizes[$k]
    [Array]::Copy($baseBytes, [int]$e[2], $d, 0, [int]$sizes[$k])
    $fs.Write($d, 0, $d.Length)
  }
}
# Pad the file out to the size written in the header. The header's totalSize is the 4-byte-aligned end
# of the last entry, but the last entry itself need not end on a boundary, so the file used to be up to
# 3 bytes SHORT of what its own header claimed (measured: declared 144,187,948 vs actual 144,187,945).
# A reader that trusts totalSize then reads past EOF.
$fs.SetLength([long]$totalSize)
$fs.Close()
Write-Host ("Packed {0}: {1} files, {2} bytes -> {3}" -f $n, $n, (Get-Item $OutPath).Length, $OutPath)
exit 0
