# A12f-Leg1.ps1 - LEG 1, Leleka flight, with the capture overlay installed.
# Sequence: launch on Alpine Assault as base Ukraine (template 15) vs a GLA-ish AI slot,
# buy SCIENCE_UkrRecon, build the Aerodrome, build the Leleka at slot 2, select it,
# command it to a distant point, and capture position evidence before/after.
param([switch]$Attach)
$ErrorActionPreference = 'Continue'
$w = 'C:\Users\libby\Default Project'
Set-Location $w
$steps = @'
preset:15
nav:664,134
wait:1500
nav:664,294
wait:3000
click:183,531
waitmatch:90000
click:400,420
wait:1500
keys:home
wait:2000
cap:A12f-leg1-anchor
'@
$steps | Set-Content 'mod\work\qa\a12f-leg1-A.txt' -Encoding ASCII
$args2 = @('-NoProfile', '-ExecutionPolicy', 'Bypass', '-File', 'tools\A19-Drive.ps1', '-StepsFile', 'mod\work\qa\a12f-leg1-A.txt', '-Log', 'mod\work\qa\a12f-leg1.log')
if ($Attach) { $args2 += '-Attach' }
& powershell @args2 2>&1 | Select-Object -Last 40
