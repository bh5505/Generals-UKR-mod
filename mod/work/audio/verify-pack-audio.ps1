# verify-pack-audio.ps1 - does the DEPLOYED pack actually contain our audio, and are the bytes ours?
# "the name is in the header" is not proof. This extracts the entry and hashes it against source.
param([string]$Big = '')
$ErrorActionPreference='Stop'
$root = Split-Path (Split-Path (Split-Path $PSScriptRoot -Parent) -Parent) -Parent
if(-not $Big){ $Big = Join-Path $root 'mod\dist\UkraineMod.big' }
$b=[IO.File]::ReadAllBytes($Big)
if([Text.Encoding]::ASCII.GetString($b,0,4) -ne 'BIGF'){ throw 'not BIGF' }
function R32([byte[]]$a,[int]$i){ $x=@($a[$i],$a[$i+1],$a[$i+2],$a[$i+3]); [array]::Reverse($x); [BitConverter]::ToUInt32($x,0) }

$sizeLE = [BitConverter]::ToUInt32($b,4)
Write-Host "archive : $Big"
Write-Host "bytes   : $($b.Length)   declared(LE): $sizeLE"
if($sizeLE -ne $b.Length){ throw 'declared size != real size' }
$count = R32 $b 8
Write-Host "entries : $count"

# The modern SAGE big uses u32 offset/size + u8 len; some builds use NUL-terminated names.
# Determine empirically: try the u8-length form, and validate every entry lands inside the file.
$p=12
$ents=New-Object System.Collections.ArrayList
$mode='u8'
$ok=$true
try{
  $q=$p
  for($i=0;$i -lt $count;$i++){
    $off=R32 $b $q
    $sz=R32 $b ($q+4)
    $nl=$b[$q+8]
    if($q+9+$nl -gt $b.Length){ $ok=$false; break }
    $nm=[Text.Encoding]::ASCII.GetString($b,$q+9,$nl)
    if(($off+$sz) -gt $b.Length -or $nm.Length -eq 0){ $ok=$false; break }
    [void]$ents.Add([pscustomobject]@{Offset=$off;Size=$sz;Name=$nm})
    $q += 9+$nl
  }
} catch { $ok=$false }
if(-not $ok -or $ents.Count -ne $count){
  # fall back: NUL-terminated names
  $mode='nul'
  $ents=New-Object System.Collections.ArrayList
  $q=$p
  for($i=0;$i -lt $count;$i++){
    $off=R32 $b $q; $sz=R32 $b ($q+4); $q+=8
    $s=$q
    while($q -lt $b.Length -and $b[$q] -ne 0){ $q++ }
    $nm=[Text.Encoding]::ASCII.GetString($b,$s,$q-$s)
    $q++
    [void]$ents.Add([pscustomobject]@{Offset=$off;Size=$sz;Name=$nm})
  }
}
Write-Host "name mode: $mode   parsed: $($ents.Count)"
if($ents.Count -ne $count){ throw "parsed $($ents.Count) of $count entries - refusing to continue" }

$targets = @(
  @{Entry='Data\Audio\Tracks\UKR_Theme.mp3'; Src='mod\uk\Data\Audio\Tracks\UKR_Theme.mp3'},
  @{Entry='Data\Audio\Tracks\UKR_Score.mp3'; Src='mod\uk\Data\Audio\Tracks\UKR_Score.mp3'},
  @{Entry='Data\INI\Music\UkrMusic.ini';     Src='mod\uk\Data\INI\Music\UkrMusic.ini'},
  @{Entry='Data\Scripts\SkirmishScripts.scb';Src='mod\uk\Data\Scripts\SkirmishScripts.scb'}
)
Write-Host ""
Write-Host ("  {0,-38} {1,10} {2,10}  {3}" -f 'entry','pack_size','src_size','hash')
$allOk=$true
foreach($t in $targets){
  $e = $ents | Where-Object { $_.Name -ieq $t.Entry } | Select-Object -First 1
  if(-not $e){ Write-Host ("  {0,-38} NOT IN PACK" -f $t.Entry); $allOk=$false; continue }
  $buf = New-Object byte[] $e.Size
  [Array]::Copy($b,$e.Offset,$buf,0,$e.Size)
  $packMd5 = [BitConverter]::ToString([Security.Cryptography.MD5]::Create().ComputeHash($buf)).Replace('-','').ToLower()
  $srcPath = Join-Path $root $t.Src
  if(Test-Path $srcPath){
    $srcMd5 = (Get-FileHash $srcPath -Algorithm MD5).Hash.ToLower()
    $mark = if($packMd5 -eq $srcMd5){ 'MATCH' } else { 'DIFFERS' }
    if($packMd5 -ne $srcMd5){ $allOk=$false }
    Write-Host ("  {0,-38} {1,10} {2,10}  {3}" -f $t.Entry,$e.Size,(Get-Item $srcPath).Length,$mark)
  } else {
    Write-Host ("  {0,-38} {1,10} {2,10}  (no source)" -f $t.Entry,$e.Size,'-')
  }
}
Write-Host ""
Write-Host ("RESULT: " + $(if($allOk){'PACK CARRIES OUR AUDIO'}else{'PACK IS STALE OR INCOMPLETE'}))
