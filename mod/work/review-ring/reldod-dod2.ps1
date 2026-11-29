# reldod-dod2.ps1 - evaluate the five Definition-of-Done conditions per faction object.
# READ-ONLY analysis. Writes CSV into mod\work\review-ring.
$ErrorActionPreference = 'Stop'
$w = 'C:\Users\libby\Default Project'
$Ukr = Join-Path $w 'mod\uk'
$rows = Import-Csv (Join-Path $w 'mod\work\review-ring\reldod-objects.csv')

# ---- CSF lookup
$csf = @{}
foreach ($ln in (Get-Content (Join-Path $w 'mod\work\review-ring\csf-dump.tsv'))) {
  $i = $ln.IndexOf("`t"); if ($i -lt 1) { continue }
  $k = $ln.Substring(0, $i).Trim()
  if (-not $csf.ContainsKey($k)) { $csf[$k] = $ln.Substring($i + 1) }
}

# ---- MappedImage (name -> texture)
$mi = @{}
foreach ($ln in (Get-Content (Join-Path $Ukr 'Data\INI\MappedImages\HandCreated\UkraineMappedImages.INI'))) {
  if ($ln -match '^\s*MappedImage\s+(\S+)') { $mi[$Matches[1]] = ''; continue }
}

# ---- models present in the ship tree
$w3d = New-Object 'System.Collections.Generic.HashSet[string]'
$wd = Join-Path $Ukr 'Art\W3D'
if (Test-Path $wd) { Get-ChildItem $wd -Filter '*.w3d' | ForEach-Object { [void]$w3d.Add($_.BaseName.ToUpper()) } }

$verDir = Join-Path $w 'mod\versions'
$latest = @(Get-ChildItem $verDir -Directory | Sort-Object Name)[-1].Name

$out = New-Object System.Collections.Generic.List[object]
foreach ($r in $rows) {
  if (-not $r.Object) { continue }
  if ($r.Kind -eq 'hole') { continue }          # rubble shells, not player deliverables
  if (-not $r.DisplayName) { continue }          # ObjectReskin of a hole

  # ---- C1: models + textures resolve
  $models = @()
  if ($r.Models) { $models = @($r.Models -split ';' | Where-Object { $_ } | Select-Object -Unique) }
  $missing = @($models | Where-Object { -not $w3d.Contains($_.ToUpper()) })
  $c1 = ($models.Count -gt 0) -and ($missing.Count -eq 0)

  # ---- C2: merged into the shipped object layer
  $c2 = Test-Path (Join-Path $Ukr ('Data\INI\Object\' + $r.File))

  # ---- C3: Ukrainian name + tooltip + cameo
  $dn = ''; if ($r.DisplayName -match '^OBJECT:(.+)$') { $dn = $csf[$Matches[1]] }
  $tp = ''; if ($r.Tooltip   -match '^OBJECT:(.+)$') { $tp = $csf[$Matches[1]] }
  $dnCyr = ($dn -match '[\u0400-\u04FF]')
  $tpCyr = ($tp -match '[\u0400-\u04FF]')
  $dnGla = ($dn -match '(?i)\bGLA\b|Terrorist|Rebel|Scorpion|Marauder|Technical|Jarmen|Quad Cannon|Angry Mob|Hijacker|Saboteur|Bomb Truck|Stinger|Palace|Black Market|Arms Dealer|Supply Stash|Tunnel')
  $btn = $r.ButtonImage
  $por = $r.SelectPortrait
  $btnUkr = ($btn -and $btn -match '^Ukr') -and $mi.ContainsKey($btn)
  $porUkr = ($por -and $por -match '^Ukr')
  $btnOk  = $btnUkr
  $porOk  = $porUkr
  $c3 = $dnCyr -and $tpCyr -and (-not $dnGla) -and $btnOk -and $porOk

  # ---- C4: in-game screenshot of THIS object that a human check looked at
  $c4 = 'NO-EVIDENCE'

  # ---- C5: a version tag contains this exact file
  $snap = Join-Path (Join-Path $verDir $latest) ('Data\INI\Object\' + $r.File)
  $c5 = $false
  if (Test-Path $snap) { $c5 = ((Get-FileHash $snap).Hash -eq (Get-FileHash (Join-Path $Ukr ('Data\INI\Object\' + $r.File))).Hash) }

  [void]$out.Add([pscustomobject]@{
    Object = $r.Object; Kind = $r.Kind; File = $r.File
    C1 = $c1; C1_Missing = ($missing -join ';')
    C2 = $c2
    C3 = $c3; C3_Name = $dn; C3_Tooltip = $tp
    C3_DnCyr = $dnCyr; C3_TpCyr = $tpCyr; C3_DnGla = $dnGla
    C3_Button = $(if($btn){$btn}else{'(blank)'}); C3_ButtonOk = $btnOk
    C3_Portrait = $(if($por){$por}else{'(blank)'}); C3_PortraitOk = $porOk
    C4 = $c4; C5 = $c5
    AllFive = ($c1 -and $c2 -and $c3 -and ($c4 -eq 'YES') -and $c5)
  })
}
$out | Export-Csv -Path (Join-Path $w 'mod\work\review-ring\reldod-dod.csv') -NoTypeInformation -Encoding UTF8

"deliverables       : $($out.Count)"
"C1 models resolve  : $(@($out | Where-Object C1).Count)  / $($out.Count)"
"C2 manifest merged : $(@($out | Where-Object C2).Count)  / $($out.Count)"
"C3 name+text+cameo : $(@($out | Where-Object C3).Count)  / $($out.Count)"
"C4 screenshot      : $(@($out | Where-Object { $_.C4 -eq 'YES' }).Count)  / $($out.Count)"
"C5 tag covers      : $(@($out | Where-Object C5).Count)  / $($out.Count)"
"ALL FIVE           : $(@($out | Where-Object AllFive).Count)  / $($out.Count)"
""
"--- C3 sub-breakdown ---"
"  name has Cyrillic    : $(@($out | Where-Object C3_DnCyr).Count)"
"  tooltip has Cyrillic : $(@($out | Where-Object C3_TpCyr).Count)"
"  name still GLA-worded: $(@($out | Where-Object C3_DnGla).Count)"
"  ButtonImage Ukrainian: $(@($out | Where-Object C3_ButtonOk).Count)"
"  SelectPortrait Ukr   : $(@($out | Where-Object C3_PortraitOk).Count)"
