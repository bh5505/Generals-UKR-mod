# parse the real entry table (numFiles=4432 from offset 16) and locate the file containing the skeleton
$big = 'C:\Program Files\EA Games\Command and Conquer Generals Zero Hour\Command and Conquer Generals Zero Hour\W3DZH.big'
$fs = [System.IO.File]::OpenRead($big)
$br = New-Object System.IO.BinaryReader($fs)
function ReadBE32($b) { [uint32](([int]$b[0] -shl 24) -bor ([int]$b[1] -shl 16) -bor ([int]$b[2] -shl 8) -bor [int]$b[3]) }
[void]$br.ReadBytes(4)
[void]$br.ReadBytes(4)
$numFiles = ReadBE32 $br.ReadBytes(4)
[void]$br.ReadBytes(4)
Write-Host ('numFiles: ' + $numFiles)
$target = 120695572L
$best = $null
for ($i = 0; $i -lt $numFiles; $i++) {
  $off = ReadBE32 $br.ReadBytes(4)
  $sz = ReadBE32 $br.ReadBytes(4)
  $bytes = @()
  do { $c = $br.ReadByte(); if ($c -ne 0) { $bytes += $c } } while ($c -ne 0)
  $path = [System.Text.Encoding]::ASCII.GetString($bytes)
  if ($off -le $target -and $target -lt ($off + $sz)) {
    $best = @{ path = $path; off = $off; sz = $sz }
    break
  }
}
if ($best) {
  Write-Host ('found: ' + $best.path + ' off=' + $best.off + ' size=' + $best.sz)
  # extract it
  $out = 'mod\work\ui\render\skel\' + [IO.Path]::GetFileName($best.path)
  $fs.Position = $best.off
  $data = $br.ReadBytes($best.sz)
  New-Item -ItemType Directory -Force -Path (Split-Path $out) | Out-Null
  [IO.File]::WriteAllBytes($out, $data)
  Write-Host ('extracted to ' + $out)
} else {
  Write-Host 'no entry covers the offset'
}
$fs.Close()
