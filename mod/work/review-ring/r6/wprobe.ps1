$ErrorActionPreference='Stop'
$root='C:\Users\libby\Default Project'
$p = Join-Path $root 'mod\work\review-ring\r6\W3DRenderLib-probe.cs'
Add-Type -TypeDefinition ([IO.File]::ReadAllText($p)) -ReferencedAssemblies @('System','System.Core') -Language CSharp
$s = New-Object W3DRenderLib.RenderSpec
$s.ModelPath = (Join-Path $root 'mod\uk\Art\W3D\UKRL2TANK.w3d')
$s.TexDir = (Join-Path $root 'mod\uk\Art\Textures')
$s.HideList = 'UKRL2TANK.L2MISSLERACK01'
$s.W = 120; $s.H = 96; $s.AzimuthDeg = 205; $s.ElevationDeg = 28; $s.FillRatio = 0.90
$s.Amb = 0.55; $s.KeyS = 0.75; $s.FillS = 0.40; $s.RimS = 0.30; $s.BgTone = 2; $s.GroundBlur = 0.9
$s.MeshFilter = 'L2CHASSIS'
$s.DebugMode = 2
$r = [W3DRenderLib.Renderer]::Run($s)
$mm = New-Object W3DRenderLib.RenderSpec
$mm.ModelPath = $s.ModelPath; $mm.TexDir = $s.TexDir; $mm.HideList = $s.HideList
$mm.W = 120; $mm.H = 96; $mm.AzimuthDeg = 205; $mm.ElevationDeg = 28; $mm.FillRatio = 0.90
$mm.MeshFilter = 'L2CHASSIS'; $mm.MaskOut = 1
$rm = [W3DRenderLib.Renderer]::Run($mm)
$w0s=New-Object 'System.Collections.Generic.HashSet[int]'
$w1s=New-Object 'System.Collections.Generic.HashSet[int]'
$w2s=New-Object 'System.Collections.Generic.HashSet[int]'
$n=0
for($i=0;$i -lt 11520;$i++){ if($rm.Px[$i*4] -gt 128){ [void]$w0s.Add([int]$r.Px[$i*4]); [void]$w1s.Add([int]$r.Px[$i*4+1]); [void]$w2s.Add([int]$r.Px[$i*4+2]); $n++ } }
Write-Host ("chassis px={0}" -f $n)
Write-Host ("distinct w0={0}  w1={1}  w2={2}" -f $w0s.Count,$w1s.Count,$w2s.Count)
Write-Host ("w0 min/max = {0}/{1}" -f ($w0s|Measure-Object -Minimum).Minimum,($w0s|Measure-Object -Maximum).Maximum)
Write-Host ("w1 min/max = {0}/{1}" -f ($w1s|Measure-Object -Minimum).Minimum,($w1s|Measure-Object -Maximum).Maximum)
