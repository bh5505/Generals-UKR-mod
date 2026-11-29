# TextureNames.ps1 - collect unique TEXTURE_NAME (0x32) strings from one or more .w3d files.
param(
  [Parameter(Mandatory=$true)][string]$Dir
)
$ErrorActionPreference = 'Stop'
function GetU32([byte[]]$d, [int]$o) {
  return ([int]$d[$o]) -bor ([int]$d[$o+1] -shl 8) -bor ([int]$d[$o+2] -shl 16) -bor ([int]$d[$o+3] -shl 24)
}
$all = @{}
foreach ($f in (Get-ChildItem (Join-Path $Dir '*.w3d') -File)) {
  $b = [System.IO.File]::ReadAllBytes($f.FullName)
  function Patch([int]$pos, [int]$end) {
    while (($pos + 8) -le $end) {
      $cid = GetU32 $b $pos
      $raw = GetU32 $b ($pos + 4)
      $size = $raw -band 0x7FFFFFFF
      $data = $pos + 8
      $cend = $data + $size
      if ($cend -gt $end) { throw "chunk overflow at $pos" }
      if ($cid -eq 0x32 -and $size -gt 0) {
        $e = $data
        while ($e -lt $cend -and $b[$e] -ne 0) { $e++ }
        $nm = [System.Text.Encoding]::ASCII.GetString($b, $data, $e - $data)
        if (-not $script:all.ContainsKey($nm)) { $script:all[$nm] = $f.Name }
      }
      if ($raw -band 0x80000000) { Patch $data $cend }
      $pos = $cend
    }
  }
  Patch 0 $b.Length
}
$all.GetEnumerator() | Sort-Object Name | ForEach-Object { "{0}  <- {1}" -f $_.Name, $_.Value }
