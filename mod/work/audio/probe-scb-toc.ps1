# probe-scb-toc.ps1 - READ ONLY. Dump the CkMp TOC name/id table so we can name every block type.
param([string]$Scb='')
$ErrorActionPreference='Stop'
$root = Split-Path (Split-Path (Split-Path $PSScriptRoot -Parent) -Parent) -Parent
if(-not $Scb){ $Scb = Join-Path $root 'mod\uk\Data\Scripts\SkirmishScripts.scb' }
$b=[IO.File]::ReadAllBytes($Scb)
$tocCount=[BitConverter]::ToInt32($b,4); $p=8
$list=New-Object System.Collections.ArrayList
for($k=0;$k -lt $tocCount;$k++){
  $len=$b[$p];$p++
  $nm=[Text.Encoding]::ASCII.GetString($b,$p,$len);$p+=$len
  $id=[BitConverter]::ToUInt32($b,$p);$p+=4
  [void]$list.Add([pscustomobject]@{Id=$id;Name=$nm})
}
"toc entries: $($tocCount)  tocEnd: $p"
foreach($e in ($list|Sort-Object Id)){ "  {0,4}  {1}" -f $e.Id,$e.Name }
