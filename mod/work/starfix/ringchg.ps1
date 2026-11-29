$ErrorActionPreference='Stop'
$ROOT='C:\Users\libby\Default Project'
. (Join-Path $ROOT 'tools\DdsOps.ps1')
$o = ReadTga (Join-Path $ROOT 'mod\work\starfix\ukr_cb_logo.orig.tga')
$n = ReadTga (Join-Path $ROOT 'mod\work\starfix\t56\ukr_cb_logo.orig.tga')
$IW=$o.W
Write-Output "changes with rho>0.80 (outer wreath zone):"
$rows=@{}
for($y=0;$y -lt $o.H;$y++){ for($x=0;$x -lt $IW;$x++){
  $i=$y*$IW+$x
  if($o.Px[$i] -eq $n.Px[$i]){continue}
  $rho=[math]::Sqrt([math]::Pow(($x-70.0)/48.5,2)+[math]::Pow(($y-54.5)/39.0,2))
  if($rho -le 0.80){continue}
  if($rows.ContainsKey($y)){ $rows[$y] += $x } else { $rows[$y] = @($x) }
}}
foreach($k in ($rows.Keys | Sort-Object)){
  $xs = $rows[$k]
  Write-Output ("y={0,3}  n={1,3}  x={2}" -f $k, $xs.Count, ($xs -join ','))
}
