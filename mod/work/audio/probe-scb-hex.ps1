# probe-scb-hex.ps1 - READ ONLY. Hexdump + ascii a byte range so the real record layout can be read
# off the file instead of assumed.
param([int]$Start=1398900,[int]$Len=1400,[string]$Scb='')
$ErrorActionPreference='Stop'
$root = Split-Path (Split-Path (Split-Path $PSScriptRoot -Parent) -Parent) -Parent
if(-not $Scb){ $Scb = Join-Path $root 'mod\uk\Data\Scripts\SkirmishScripts.scb' }
$b=[IO.File]::ReadAllBytes($Scb)
$end=[Math]::Min($b.Length,$Start+$Len)
for($i=$Start;$i -lt $end;$i+=16){
  $sb=New-Object System.Text.StringBuilder
  for($j=0;$j -lt 16 -and ($i+$j) -lt $end;$j++){
    [void]$sb.Append(('{0:x2} ' -f $b[$i+$j]))
  }
  $asc=New-Object System.Text.StringBuilder
  for($j=0;$j -lt 16 -and ($i+$j) -lt $end;$j++){
    $c=$b[$i+$j]
    if($c -ge 32 -and $c -lt 127){ [void]$asc.Append([char]$c) } else { [void]$asc.Append('.') }
  }
  "{0,9}  {1,-48} |{2}|" -f $i,$sb.ToString(),$asc.ToString()
}
