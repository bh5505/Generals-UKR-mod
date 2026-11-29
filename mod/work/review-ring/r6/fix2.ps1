$p='tools\W3DRenderAudit.ps1'
$c=[IO.File]::ReadAllText((Resolve-Path $p).Path)
$c=$c.Replace('Join-Path $W3DDir $knownTwinA','Join-Path $script:W3DRoot $knownTwinA')
$c=$c.Replace('Join-Path $W3DDir $knownTwinB','Join-Path $script:W3DRoot $knownTwinB')
$c=$c.Replace('Join-Path $W3DDir $knownDiff','Join-Path $script:W3DRoot $knownDiff')
[IO.File]::WriteAllText((Resolve-Path $p).Path,$c)
Write-Host "fixed"
