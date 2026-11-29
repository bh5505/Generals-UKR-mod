param([Parameter(Mandatory=$true)][string]$Path)
$b = [System.IO.File]::ReadAllBytes($Path)
if ($b.Length -lt 0x80) { Write-Output "$Path : TOO SHORT"; return }
if ($b[0] -ne 0x4D -or $b[1] -ne 0x5A) { Write-Output "$Path : not MZ"; return }
$off = [BitConverter]::ToInt32($b, 0x3C)
if ($off -lt 0 -or $off + 6 -gt $b.Length) { Write-Output "$Path : bad PE offset $off"; return }
if ($b[$off] -ne 0x50 -or $b[$off+1] -ne 0x45) { Write-Output "$Path : no PE sig at $off"; return }
$machine = [BitConverter]::ToUInt16($b, $off + 4)
$arch = switch ($machine) { 0x14c { '32bit' }; 0x8664 { '64bit' }; 0x200 { 'ARM' }; default { "0x{0:x}" -f $machine } }
Write-Output ("{0} : {1} (machine 0x{2:x}, {3:N0} bytes)" -f $Path, $arch, $machine, $b.Length)
