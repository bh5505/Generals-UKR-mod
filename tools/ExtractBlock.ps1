param(
  [string]$SrcFile,
  [int]$StartLine,
  [string]$OutFile,
  [string]$Name
)
$ErrorActionPreference = 'Stop'
$w = (Get-Location).Path
$t = Get-Content $SrcFile
$line = $t[$StartLine - 1]
Write-Output "block starts at L$StartLine: $line"
# find End
$e = $StartLine
while ($e -lt $t.Count -and $t[$e - 1] -notmatch '^End\s*$') { $e++ }
Write-Output "block ends at L$e (len $($e - $StartLine + 1) lines)"
$block = $t[($StartLine - 1)..($e - 1)]
# rename the object so it does not collide with the base
$block[0] = $block[0] -replace 'Object\s+\w+', ('Object TestCtrl_' + $Name)
$block | Set-Content $OutFile -Encoding ASCII
Write-Output "wrote $OutFile with $($block.Count) lines"
