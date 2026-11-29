# A19-TexCensus.ps1 v2 - texture census: which texture names have NO local file, listed with refs.
$ErrorActionPreference = 'Stop'
$proj = 'C:\Users\libby\Default Project'
$w3dDir = Join-Path $proj 'mod\uk\Art\W3D'
$texDir = Join-Path $proj 'mod\uk\Art\Textures'
$known = @{}
Get-ChildItem $texDir -File | ForEach-Object { $known[$_.BaseName.ToLower()] = 1 }

function U32([byte[]]$d, [int]$o) { return ([int]$d[$o]) -bor ([int]$d[$o+1] -shl 8) -bor ([int]$d[$o+2] -shl 16) -bor ([int]$d[$o+3] -shl 24) }
function StrAt([byte[]]$d, [int]$o, [int]$n) { $e = $o; while ($e -lt ($o + $n) -and $d[$e] -ne 0) { $e++ }; [System.Text.Encoding]::ASCII.GetString($d, $o, $e - $o) }
$script:FileFor = @{}
function Walk([byte[]]$b, [string]$fname, [int]$start, [int]$end) {
  $p = $start
  while ($p + 8 -le $end) {
    $cid = U32 $b $p
    $raw = U32 $b ($p + 4)
    $size = $raw -band 0x7FFFFFFF
    $data = $p + 8
    if ($size -le 0) { break }
    if (($data + $size) -gt $end) { break }
    if ($cid -eq 0x32 -and $size -ge 4) {
      $cap = $size; if ($cap -gt 64) { $cap = 64 }
      $t = (StrAt $b $data $cap).Trim()
      if ($t.Length -gt 0) {
        if (-not $script:FileFor.ContainsKey($t)) { $script:FileFor[$t] = New-Object System.Collections.Generic.List[string] }
        [void]$script:FileFor[$t].Add($fname)
      }
    }
    elseif ($raw -band 0x80000000) {
      Walk $b $fname $data ($data + $size)
    }
    $p = $data + $size
  }
}
Get-ChildItem $w3dDir -Filter '*.w3d' | ForEach-Object {
  $bytes = [System.IO.File]::ReadAllBytes($_.FullName)
  Walk $bytes $_.Name 0 $bytes.Length
}
$missing = New-Object System.Collections.Generic.List[string]
foreach ($t in ($script:FileFor.Keys | Sort-Object)) {
  $key = $t.ToLower()
  $key = ($key -split '\.')[0]
  if ($known.ContainsKey($key)) { continue }
  if ($key -match '^housecolor') { continue }
  [void]$missing.Add($t)
}
Write-Host ('texture names with no local file: ' + $missing.Count)
$missing | ForEach-Object {
  $files = ($script:FileFor[$_] | Sort-Object -Unique)
  $_ + ' [' + $files.Count + ' files: ' + (($files | Select-Object -First 8) -join ', ') + ((if ($files.Count -gt 8) { ', ...' } else { '' })) + ']'
} | Out-File (Join-Path $proj 'mod\work\ui\texture-census.tsv') -Encoding ASCII
$missing | ForEach-Object {
  $files = ($script:FileFor[$_] | Sort-Object -Unique)
  $_ + ' [' + $files.Count + ' files]'
}
