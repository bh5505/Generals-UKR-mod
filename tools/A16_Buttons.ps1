param(
  [string]$BtnDir = 'C:\Users\libby\Default Project\mod\uk\Data\INI\CommandButton'
)
$ErrorActionPreference='Stop'
$rows=New-Object System.Collections.Generic.List[object]
foreach($f in (Get-ChildItem $BtnDir -Filter '*.ini')){
  $lines=[System.IO.File]::ReadAllLines($f.FullName)
  $cur=$null
  for($i=0;$i -lt $lines.Count;$i++){
    $s=$lines[$i] -replace '\s*;.*$',''
    if($s -match '^\s*CommandButton\s+(\S+)'){ if($cur){$rows.Add($cur)}; $cur=[ordered]@{Name=$matches[1];File=$f.Name;Line=$i+1;Cmd='';Img='';Sci='';Obj='';Border=''}; continue }
    if(-not $cur){continue}
    if($s -match '^\s*Command\s*=\s*(\S+)'){$cur['Cmd']=$matches[1]}
    if($s -match '^\s*ButtonImage\s*=\s*(\S+)'){$cur['Img']=$matches[1]}
    if($s -match '^\s*Science\s*=\s*(.+)$'){$cur['Sci']=$matches[1].Trim()}
    if($s -match '^\s*Object\s*=\s*(\S+)'){$cur['Obj']=$matches[1]}
    if($s -match '^\s*ButtonBorderType\s*=\s*(\S+)'){$cur['Border']=$matches[1]}
    if($s -match '^\s*End\s*$'){ $rows.Add($cur); $cur=$null }
  }
  if($cur){$rows.Add($cur)}
}
"{0,-52} {1,-24} {2,-22} {3}" -f 'BUTTON','COMMAND','IMAGE','SCIENCE'
'-'*130
foreach($r in ($rows | Sort-Object Cmd,Name)){
  "{0,-52} {1,-24} {2,-22} {3}" -f $r.Name,$r.Cmd,$r.Img,$r.Sci
}
''
"total $($rows.Count)"
''
'=== by command ==='
$rows | Group-Object Cmd | Sort-Object Name | ForEach-Object { "  {0,-24} {1}" -f $_.Name, $_.Count }
