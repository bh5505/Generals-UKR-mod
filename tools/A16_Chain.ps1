# A16_Chain.ps1 - full UI draw chain: CommandSet slot -> CommandButton -> ButtonImage -> MappedImage -> rect.
#
# WHY: A16_Classify only looked at CommandButtons WE define. The build bar is populated by CommandSets,
# and a CommandSet slot can name a button that resolves to the BASE GAME, to a button whose ButtonImage
# we never wrote, or to nothing at all. Every one of those draws a live, clickable, black tile.
# This walks the chain the engine walks and reports the terminal state of each slot.
param(
  [string]$OurIni   = 'C:\Users\libby\Default Project\mod\uk\Data\INI',
  [string]$RetailIni= 'C:\Users\libby\Default Project\mod\work\inizzh\Data\INI',
  [string]$TexDir   = 'C:\Users\libby\Default Project\mod\uk\Art\Textures',
  [string]$RetailTex= 'C:\Users\libby\Default Project\mod\work\inizzh\Art\Textures',
  [switch]$All
)
$ErrorActionPreference='Stop'

function Parse-Buttons([string[]]$files){
  $h=@{}
  foreach($f in $files){
    $lines=[System.IO.File]::ReadAllLines($f); $cur=$null; $img=''; $ln=0
    for($i=0;$i -lt $lines.Count;$i++){
      $s=$lines[$i] -replace '\s*;.*$',''
      if($s -match '^\s*CommandButton\s+(\S+)'){ $cur=$matches[1]; $img=''; $ln=$i+1; continue }
      if(-not $cur){continue}
      if($s -match '^\s*ButtonImage\s*=\s*(\S+)'){ $img=$matches[1] }
      if($s -match '^\s*End\s*$'){ $h[$cur]=@{Image=$img;File=(Split-Path $f -Leaf);Line=$ln}; $cur=$null }
    }
  }
  return $h
}

function Parse-Sets([string[]]$files){
  $h=@{}
  foreach($f in $files){
    $lines=[System.IO.File]::ReadAllLines($f); $cur=$null; $slots=@{}; $ln=0
    for($i=0;$i -lt $lines.Count;$i++){
      $s=$lines[$i] -replace '\s*;.*$',''
      if($s -match '^\s*CommandSet\s+(\S+)'){ $cur=$matches[1]; $slots=@{}; $ln=$i+1; continue }
      if(-not $cur){continue}
      if($s -match '^\s*(\d+)\s*=\s*(\S+)'){ $slots[[int]$matches[1]]=$matches[2] }
      if($s -match '^\s*End\s*$'){ $h[$cur]=@{Slots=$slots;File=(Split-Path $f -Leaf);Line=$ln}; $cur=$null }
    }
  }
  return $h
}

function Parse-Images([string[]]$files){
  $h=@{}
  foreach($f in $files){
    $lines=[System.IO.File]::ReadAllLines($f); $cur=$null; $tex=''; $co=''; $ln=0
    for($i=0;$i -lt $lines.Count;$i++){
      $s=$lines[$i] -replace '\s*;.*$',''
      if($s -match '^\s*MappedImage\s+(\S+)'){ $cur=$matches[1]; $tex=''; $co=''; $ln=$i+1; continue }
      if(-not $cur){continue}
      if($s -match '^\s*Texture\s*=\s*(\S+)'){ $tex=$matches[1] }
      if($s -match '^\s*Coords\s*=\s*(.+)$'){ $co=$matches[1].Trim() }
      if($s -match '^\s*End\s*$'){ $h[$cur]=@{Texture=$tex;Coords=$co;File=(Split-Path $f -Leaf);Line=$ln}; $cur=$null }
    }
  }
  return $h
}

$ourBtn   = Parse-Buttons @(Get-ChildItem "$OurIni\CommandButton" -Filter '*.ini' | % FullName)
$retBtn   = Parse-Buttons @(@("$RetailIni\CommandButton.ini") + @(Get-ChildItem "$RetailIni\CommandButton" -Filter '*.ini' -ErrorAction SilentlyContinue | % FullName) | ? { Test-Path $_ })
$ourSet   = Parse-Sets    @(Get-ChildItem "$OurIni\CommandSet" -Filter '*.ini' | % FullName)
$retSet   = Parse-Sets    @(@("$RetailIni\CommandSet.ini") + @(Get-ChildItem "$RetailIni\CommandSet" -Filter '*.ini' -ErrorAction SilentlyContinue | % FullName) | ? { Test-Path $_ })
$ourImg   = Parse-Images  @(Get-ChildItem "$OurIni\MappedImages" -Recurse -Include '*.ini','*.INI' | % FullName)
$retImg   = Parse-Images  @(Get-ChildItem "$RetailIni\MappedImages" -Recurse -Include '*.ini','*.INI' -ErrorAction SilentlyContinue | % FullName)

"our buttons   : $($ourBtn.Count)   retail buttons : $($retBtn.Count)"
"our sets      : $($ourSet.Count)   retail sets    : $($retSet.Count)"
"our images    : $($ourImg.Count)   retail images  : $($retImg.Count)"
''

$problems = New-Object System.Collections.Generic.List[object]
$slotCount = 0
foreach($setName in ($ourSet.Keys | Sort-Object)){
  if(-not $All -and $setName -notmatch 'SCIENCE|CommandSet$'){ }
  $set=$ourSet[$setName]
  foreach($idx in ($set.Slots.Keys | Sort-Object)){
    $slotCount++
    $btnName=$set.Slots[$idx]
    $btn=$null; $src=''
    if($ourBtn.ContainsKey($btnName)){ $btn=$ourBtn[$btnName]; $src='ours' }
    elseif($retBtn.ContainsKey($btnName)){ $btn=$retBtn[$btnName]; $src='retail' }
    else {
      $problems.Add([pscustomobject]@{Set=$setName;Slot=$idx;Button=$btnName;Kind='NO SUCH BUTTON';Detail='';Image='';Tex=''})
      continue
    }
    $imName=$btn.Image
    if(-not $imName -or $imName -eq 'None'){
      $problems.Add([pscustomobject]@{Set=$setName;Slot=$idx;Button=$btnName;Kind='BUTTON HAS NO IMAGE';Detail=$src;Image='';Tex=''})
      continue
    }
    $im=$null; $imSrc=''
    if($ourImg.ContainsKey($imName)){ $im=$ourImg[$imName]; $imSrc='ours' }
    elseif($retImg.ContainsKey($imName)){ $im=$retImg[$imName]; $imSrc='retail' }
    else {
      $problems.Add([pscustomobject]@{Set=$setName;Slot=$idx;Button=$btnName;Kind='IMAGE NOT DEFINED';Detail=$src;Image=$imName;Tex=''})
      continue
    }
    # texture present?
    $tp=Join-Path $TexDir $im.Texture
    $tr=Join-Path $RetailTex $im.Texture
    $texSrc = if(Test-Path $tp){'ours'} elseif(Test-Path $tr){'retail'} else {'MISSING'}
    if($texSrc -eq 'MISSING'){
      $problems.Add([pscustomobject]@{Set=$setName;Slot=$idx;Button=$btnName;Kind='TEXTURE MISSING';Detail="$src/$imSrc";Image=$imName;Tex=$im.Texture})
      continue
    }
    if($src -eq 'retail' -or $imSrc -eq 'retail'){
      $problems.Add([pscustomobject]@{Set=$setName;Slot=$idx;Button=$btnName;Kind='BASE GAME ART';Detail="$src/$imSrc/$texSrc";Image=$imName;Tex=$im.Texture})
    }
  }
}

"command set slots walked : $slotCount"
"problem slots            : $($problems.Count)"
''
$problems | Group-Object Kind | Sort-Object Count -Descending | ForEach-Object {
  "  {0,-22} {1}" -f $_.Name, $_.Count
}
''
foreach($grp in ($problems | Group-Object Kind)){
  ''
  "=== $($grp.Name) ==="
  $grp.Group | Sort-Object Set,Slot | ForEach-Object {
    '  {0,-42} slot {1,-3} {2,-46} {3,-22} {4}' -f $_.Set,$_.Slot,$_.Button,$_.Image,$_.Tex
  }
}
