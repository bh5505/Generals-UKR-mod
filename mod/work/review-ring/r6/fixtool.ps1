$p = 'tools\W3DRenderAudit.ps1'
$c = [IO.File]::ReadAllText((Resolve-Path $p).Path)
$c = $c.Replace("`$script:Root = Split-Path -Parent `$MyInvocation.MyCommand.Path", "`$script:Root = `$PSScriptRoot")
$c = $c.Replace("Join-Path `$script:Root 'tools\W3DRender.ps1'", "Join-Path `$script:Root 'tools\W3DRender.ps1'")
$c = $c.Replace("Join-Path `$script:Root 'mod\uk\Art\Textures'", "Join-Path `$script:Root 'mod\uk\Art\Textures'")
[IO.File]::WriteAllText((Resolve-Path $p).Path, $c)
Write-Host "patched to PSScriptRoot"
