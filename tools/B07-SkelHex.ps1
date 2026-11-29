$big = 'C:\Program Files\EA Games\Command and Conquer Generals Zero Hour\Command and Conquer Generals\W3D.big'
$fs = [System.IO.File]::OpenRead($big)
$br = New-Object System.IO.BinaryReader($fs)
function ReadBE32L($br) { $b = $br.ReadBytes(4); return ([int64]$b[0] -shl 24) -bor ([int64]$b[1] -shl 16) -bor ([int64]$b[2] -shl 8) -bor [int64]$b[3] }
[void]$br.ReadBytes(8)
$numFiles = ReadBE32L $br
[void]$br.ReadBytes(4)
$entries = New-Object System.Collections.ArrayList
for ($i = 0; $i -lt $numFiles; $i++) {
  $off = ReadBE32L $br
  $sz = ReadBE32L $br
  $bytes = @()
  do { $c = $br.ReadByte(); if ($c -ne 0) { $bytes += $c } } while ($c -ne 0)
  [void]$entries.Add(@($off, $sz, [System.Text.Encoding]::ASCII.GetString($bytes)))
}
$out = 'mod\work\ui\render\skel'
New-Item -ItemType Directory -Force -Path $out | Out-Null
foreach ($e in $entries) {
  if ($e[2] -match '(?i)UIWRKR_SKL\.W3D|NIHERO_SKL\.W3D') {
    $fs.Position = $e[0]
    $data = $br.ReadBytes($e[1])
    $name = [IO.Path]::GetFileName($e[2])
    [IO.File]::WriteAllBytes((Join-Path $out $name), $data)
    Write-Host ('extracted ' + $e[2] + ' (' + $e[1] + ')')
  }
}
$fs.Close()
Write-Host 'done'
