# R04-ButtonContext.ps1 - for each cameo image name, print the CommandButton(s) that use it:
# name, Command, Object, TextLabel. Establishes the real SUBJECT of every icon so art can match it.
param([string]$Names = 'UkrSAArtillery,UkrSUScudLauncher,UkrSUScudStorm,UkrSUInflatableHimars,UkrSUHijacker,UkrSURebel,UkrSUSaboteur,UkrSUWorker,UkrSABattleDrone,UkrSAScout,UkrSASpGunship,UkrSUGPS01,UkrSUHeadquarters,UkrSUPalace,UkrSNMig,UkrSSMigArmor')
$ErrorActionPreference = 'Stop'
$want = @($Names -split ',' | ForEach-Object { $_.Trim() } | Where-Object { $_ })
$seen = @{}
foreach ($f in (Get-ChildItem 'mod\uk\Data\INI\CommandButton' -Filter '*.ini')) {
  $cur = @{}; $inBtn = $false
  foreach ($line in [IO.File]::ReadLines($f.FullName)) {
    if ($line -match '^\s*CommandButton\s+(\S+)') { $cur = @{ name = $Matches[1] }; $inBtn = $true; continue }
    if ($inBtn) {
      if ($line -match '^\s*ButtonImage\s*=\s*(\S+)') { $cur.img = $Matches[1] }
      elseif ($line -match '^\s*Command\s*=\s*(\S+)') { $cur.cmd = $Matches[1] }
      elseif ($line -match '^\s*Object\s*=\s*(\S+)') { $cur.obj = $Matches[1] }
      elseif ($line -match '^\s*(?:TextLabel|DescriptLabel)\s*=\s*(\S+)') { if (-not $cur.lbl) { $cur.lbl = $Matches[1] } }
      elseif ($line -match '^\s*End\s*$') {
        if ($cur.img -and ($want -contains $cur.img)) {
          $k = $cur.img + '|' + $cur.name
          if (-not $seen.ContainsKey($k)) {
            $seen[$k] = 1
            '{0,-24} <- {1,-46} cmd={2,-12} obj={3,-32} lbl={4}' -f $cur.img, $cur.name, $cur.cmd, $cur.obj, $cur.lbl
          }
        }
        $inBtn = $false
      }
    }
  }
}
