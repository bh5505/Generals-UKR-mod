# A19-ObjInventory.ps1 - dump per-object key fields from the Ukraine object INIs.
param(
  [string[]]$Globs = @('mod\uk\Data\INI\Object\*.ini'),
  [string]$OutFile = 'mod\work\capture\objinventory.tsv'
)
$ErrorActionPreference = 'Stop'
New-Item -ItemType Directory -Force (Split-Path -Parent $OutFile) | Out-Null
$rows = New-Object System.Collections.ArrayList
foreach ($g in $Globs) {
  foreach ($f in (Get-ChildItem $g)) {
    $cur = $null
    foreach ($ln in (Get-Content $f.FullName)) {
      if ($ln -match '^Object\s+(\S+)') {
        if ($cur) { [void]$rows.Add($cur) }
        $cur = [ordered]@{ Obj=$Matches[1]; File=$f.Name; DisplayName=''; EditorName=''; SelectPortrait=''; ButtonImage=''; BuildCost=''; BuildTime=''; Prereq=''; CommandSet=''; Side=''; CommandSetList='' }
        continue
      }
      if ($cur -and $ln -match '^\s*End\s*$') { [void]$rows.Add($cur); $cur = $null; continue }
      if ($cur) {
        if ($ln -match '^\s*DisplayName\s*=\s*(\S+)') { $cur.DisplayName = $Matches[1] }
        elseif ($ln -match '^\s*EditorName\s*=\s*(\S+)') { $cur.EditorName = $Matches[1] }
        elseif ($ln -match '^\s*SelectPortrait\s*=\s*(\S+)') { $cur.SelectPortrait = $Matches[1] }
        elseif ($ln -match '^\s*ButtonImage\s*=\s*(\S+)') { $cur.ButtonImage = $Matches[1] }
        elseif ($ln -match '^\s*BuildCost\s*=\s*(\S+)') { $cur.BuildCost = $Matches[1] }
        elseif ($ln -match '^\s*BuildTime\s*=\s*(\S+)') { $cur.BuildTime = $Matches[1] }
        elseif ($ln -match '^\s*Prerequisites\s*=\s*(\S.*)$') { $cur.Prereq = $Matches[1].Trim() }
        elseif ($ln -match '^\s*CommandSet\s*=\s*(\S+)') { $cur.CommandSet = $Matches[1] }
        elseif ($ln -match '^\s*Side\s*=\s*(\S+)') { $cur.Side = $Matches[1] }
        elseif ($ln -match '^\s*Buildable\s*=\s*(\S+)') { $cur.CommandSetList = $Matches[1] }
      }
    }
    if ($cur) { [void]$rows.Add($cur) }
  }
}
$sb = New-Object System.Text.StringBuilder
[void]$sb.AppendLine("Obj`tFile`tSide`tDisplayName`tEditorName`tSelectPortrait`tButtonImage`tBuildCost`tBuildTime`tPrereq`tCommandSet`tBuildable")
foreach ($r in $rows) {
  [void]$sb.AppendLine(($r.Values -join "`t"))
}
[System.IO.File]::WriteAllText($OutFile, $sb.ToString(), [System.Text.Encoding]::ASCII)
Write-Host ("wrote {0} objects -> {1}" -f $rows.Count, $OutFile)
