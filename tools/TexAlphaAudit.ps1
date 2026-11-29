# TexAlphaAudit.ps1 - every shipped TGA: dimensions, bpp, alpha min/max, all-zero-alpha flag.
# An all-zero-alpha texture renders as a void (geometry present, nothing visible).
param([string]$Dir = 'C:\Users\libby\Default Project\mod\uk\Art\Textures')
$ErrorActionPreference = 'Stop'
$bad = 0
$rows = New-Object System.Collections.Generic.List[string]
foreach ($f in (Get-ChildItem $Dir -Filter '*.tga' | Sort-Object Name)) {
  $b = [System.IO.File]::ReadAllBytes($f.FullName)
  $type = $b[2]
  $w = ([int]$b[12]) -bor ([int]$b[13] -shl 8)
  $h = ([int]$b[14]) -bor ([int]$b[15] -shl 8)
  $bpp = $b[16]
  $desc = $b[17]
  $off = 18 + ($b[0])
  $amin = 255; $amax = 0; $zero = 0; $n = 0
  if ($bpp -eq 32) {
    for ($i = $off + 3; $i -lt $b.Length; $i += 4) {
      $a = [int]$b[$i]
      if ($a -lt $amin) { $amin = $a }
      if ($a -gt $amax) { $amax = $a }
      if ($a -eq 0) { $zero++ }
      $n++
    }
  }
  $flag = ''
  if ($bpp -ne 32) { $flag = 'NOT-32BPP'; $bad++ }
  elseif ($amax -eq 0) { $flag = 'ALL-TRANSPARENT'; $bad++ }
  elseif ($type -ne 2 -and $type -ne 3) { $flag = 'BAD-TYPE'; $bad++ }
  $rows.Add(('{0,-26} {1,4}x{2,-4} bpp={3,2} desc=0x{4:X2} alpha={5,3}..{6,3} zero={7,6}/{8,-6} {9}' -f `
    $f.Name, $w, $h, $bpp, $desc, $amin, $amax, $zero, $n, $flag))
}
$rows | ForEach-Object { $_ }
''
"textures audited: $($rows.Count)"
"problem textures: $bad"
