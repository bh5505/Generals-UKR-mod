# DumpHlod.ps1 - find HLOD chunk (0x00000700) in a .w3d and dump sub-object names/transforms
param([Parameter(Mandatory=$true)][string]$Path)
$b = [System.IO.File]::ReadAllBytes($Path)
$hits = @()
for ($i = 0; $i -le $b.Length - 8; $i++) {
  if ($b[$i] -eq 0 -and $b[$i+1] -eq 0x70 -and $b[$i+2] -eq 0 -and $b[$i+3] -eq 0) {
    $size = [int]$b[$i+4] + ([int]$b[$i+5] -shl 8) + ([int]$b[$i+6] -shl 16)
    if ($size -ge 40 -and $size -le 4096) { $hits += ,@($i, $size) }
  }
}
"HLOD candidate chunks: $($hits.Count)"
foreach ($h in $hits) {
  $off = $h[0]; $size = $h[1]
  "=== HLOD at file offset $off, size $size"
  $hdr = [System.Text.Encoding]::ASCII.GetString($b, $off + 8, [Math]::Min(40, $size))
  "header raw: " + ($hdr -replace '[^\x20-\x7E]', '.')
  $p = $off + 8 + 40
  $laId = [int]$b[$p] + ([int]$b[$p+1] -shl 8) + ([int]$b[$p+2] -shl 16) + ([int]$b[$p+3] -shl 24)
  $laSz = [int]$b[$p+4] + ([int]$b[$p+5] -shl 8) + ([int]$b[$p+6] -shl 16)
  "LOD_ARRAY id=0x{0:X8} size=$laSz" -f $laId
  $q = $p + 8
  $cnt = [int]$b[$q] + ([int]$b[$q+1] -shl 8) + ([int]$b[$q+2] -shl 16) + ([int]$b[$q+3] -shl 24)
  "array count field: $cnt"
  $q += 8
  $remaining = $laSz - 8
  $n = [int][Math]::Floor($remaining / 36)
  "sub objects (36B each): $n, bytes left: $($remaining - $n*36)"
  for ($i = 0; $i -lt $n; $i++) {
    $o = $q + $i * 36
    $nm = [System.Text.Encoding]::ASCII.GetString($b, $o, 16) -replace '\0.*$', ''
    $fv = @()
    for ($k = 0; $k -lt 5; $k++) {
      $fv += ('{0:0.###}' -f ([System.BitConverter]::ToSingle($b, $o + 16 + $k * 4)))
    }
    "  [$i] name='$nm'  f=[{0} {1} {2} | {3} {4}]" -f $fv[0], $fv[1], $fv[2], $fv[3], $fv[4]
  }
  # tail bytes after sub-objects (the ~112 extra)
  $tail = $q + $n * 36
  $tl = $remaining - $n * 36
  if ($tl -gt 0) {
    $hex = ''
    for ($i = 0; $i -lt $tl; $i++) { $hex += ('{0:X2} ' -f $b[$tail + $i]) }
    "tail $tl B: $hex"
  }
}
