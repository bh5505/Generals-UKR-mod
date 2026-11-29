# AD-Dbg.ps1 - print resolved paths, to find the too-long-path cause.
$root = Split-Path $PSScriptRoot -Parent
$Out = 'mod\work\review-ring\AD-rank.csv'
$p = Join-Path $root $Out
'root = [{0}]' -f $root
'Out  = [{0}]' -f $Out
'p    = [{0}]  len={1}' -f $p, $p.Length
'pwd  = [{0}]' -f (Get-Location).Path
