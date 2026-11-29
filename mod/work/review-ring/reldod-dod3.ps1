# reldod-dod3.ps1 - evaluate the five DoD conditions per faction deliverable (corrected).
# C3 = Ukrainian naming convention per mod\work\text\NAMING.md: ASCII transliteration, no Cyrillic,
#      no GLA vocabulary, cameo + portrait resolve to OUR MappedImages (not inherited base art).
# READ-ONLY.
$ErrorActionPreference = 'Stop'
$w = 'C:\Users\libby\Default Project'
$Ukr = Join-Path $w 'mod\uk'

$rows = Import-Csv (Join-Path $w 'mod\work\review-ring\reldod-objects.csv')
$btns = Import-Csv (Join-Path $w 'mod\work\review-ring\reldod-buttons.csv')

# ---- CSF label -> text
$csf = @{}
foreach ($ln in (Get-Content (Join-Path $w 'mod\work\review-ring\csf-dump.tsv'))) {
  $i = $ln.IndexOf("`t"); if ($i -lt 1) { continue }
  $k = $ln.Substring(0, $i).Trim()
  if (-not $csf.ContainsKey($k)) { $csf[$k] = $ln.Substring($i + 1) }
}

# ---- our MappedImage names
$mi = New-Object 'System.Collections.Generic.HashSet[string]'
foreach ($ln in (Get-Content (Join-Path $Ukr 'Data\INI\MappedImages\HandCreated\UkraineMappedImages.INI'))) {
  if ($ln -match '^\s*MappedImage\s+(\S+)') { [void]$mi.Add($Matches[1]) }
}

# ---- models in the ship tree
$w3d = New-Object 'System.Collections.Generic.HashSet[string]'
$wd = Join-Path $Ukr 'Art\W3D'
if (Test-Path $wd) { Get-ChildItem $wd -Filter '*.w3d' | ForEach-Object { [void]$w3d.Add($_.BaseName.ToUpper()) } }

# GLA vocabulary that must NOT appear in a player-visible string
$glaWords = '(?i)\b(GLA|Global Liberation|Rebel|Terrorist|Scorpion|Marauder|Technical|Jarmen|Kassad|Thrax|Juhziz|Quad Cannon|Angry Mob|Hijacker|Saboteur|Bomb Truck|Demo Trap|Stinger Site|Palace|Black Market|Arms Dealer|Supply Stash|Tunnel Network|Anthrax|Toxin|Worker)\b'

$verDir = Join-Path $w 'mod\versions'
$latest = @(Get-ChildItem $verDir -Directory | Sort-Object Name)[-1].Name

$out = New-Object System.Collections.Generic.List[object]
foreach ($r in $rows) {
  if (-not $r.Object) { continue }
  if ($r.Kind -eq 'hole') { continue }
  if (-not $r.DisplayName) { continue }

  # ---------- C1 models + textures resolve
  $models = @()
  if ($r.Models) { $models = @($r.Models -split ';' | Where-Object { $_ } | Select-Object -Unique) }
  $missing = @($models | Where-Object { -not $w3d.Contains($_.ToUpper()) })
  $c1 = ($models.Count -gt 0) -and ($missing.Count -eq 0)

  # ---------- C2 merged into the shipped object layer
  $c2 = Test-Path (Join-Path $Ukr ('Data\INI\Object\' + $r.File))

  # ---------- C3 name + tooltip + cameo Ukrainian
  $dn = ''; if ($r.DisplayName -match '^OBJECT:(.+)$') { $dn = $csf[$Matches[1]] }
  # object's own build button (the one the player clicks)
  $myBtns = @($btns | Where-Object { $_.Object -eq $r.Object })
  $b = $myBtns | Select-Object -First 1
  $btnText = ''; $btnTip = ''; $btnImg = ''
  if ($b) {
    if ($b.TextLabel     -match '^[^:]+:(.+)$') { $btnText = $csf[$Matches[1]] }
    if ($b.DescriptLabel -match '^[^:]+:(.+)$') { $btnTip  = $csf[$Matches[1]] }
    $btnImg = $b.ButtonImage
  }
  $dnOk      = ($dn -ne '') -and ($dn -notmatch $glaWords)
  $btnTextOk = ($btnText -ne '') -and ($btnText -notmatch $glaWords)
  $btnTipOk  = ($btnTip -ne '') -and ($btnTip -notmatch $glaWords)
  # cameo: the button image the player actually sees, plus the object's own declared pair
  $cameoOk = ($btnImg -ne '') -and $mi.Contains($btnImg) -and ($btnImg -match '^Ukr')
  $objBtnOk = ($r.ButtonImage -match '^Ukr') -and $mi.Contains($r.ButtonImage)
  $porOk    = ($r.SelectPortrait -match '^Ukr') -and $mi.Contains($r.SelectPortrait)
  $c3 = $dnOk -and $btnTextOk -and $btnTipOk -and $cameoOk -and $objBtnOk -and $porOk

  # ---------- C4 in-game screenshot of THIS object, looked at
  $c4 = 'NO-EVIDENCE'

  # ---------- C5 a tag covers this file
  $snap = Join-Path (Join-Path $verDir $latest) ('Data\INI\Object\' + $r.File)
  $c5 = $false
  if (Test-Path $snap) { $c5 = ((Get-FileHash $snap).Hash -eq (Get-FileHash (Join-Path $Ukr ('Data\INI\Object\' + $r.File))).Hash) }

  [void]$out.Add([pscustomobject]@{
    Object = $r.Object; Kind = $r.Kind
    C1 = $c1; C1_Missing = ($missing -join ';'); C1_Models = $models.Count
    C2 = $c2
    C3 = $c3
    C3_DisplayName = $dn; C3_DnOk = $dnOk
    C3_ButtonText = $btnText; C3_BtnTextOk = $btnTextOk
    C3_Tooltip = $btnTip; C3_TipOk = $btnTipOk
    C3_Cameo = $btnImg; C3_CameoOk = $cameoOk
    C3_ObjButton = $r.ButtonImage; C3_ObjBtnOk = $objBtnOk
    C3_Portrait = $r.SelectPortrait; C3_PortOk = $porOk
    C4 = $c4; C5 = $c5
    AllFive = ($c1 -and $c2 -and $c3 -and ($c4 -eq 'YES') -and $c5)
  })
}
$out | Export-Csv -Path (Join-Path $w 'mod\work\review-ring\reldod-dod.csv') -NoTypeInformation -Encoding UTF8

$n = $out.Count
"deliverables       : $n"
"C1 models resolve  : $(@($out | Where-Object C1).Count)  / $n"
"C2 manifest merged : $(@($out | Where-Object C2).Count)  / $n"
"C3 name+text+cameo : $(@($out | Where-Object C3).Count)  / $n"
"C4 screenshot      : $(@($out | Where-Object { $_.C4 -eq 'YES' }).Count)  / $n"
"C5 tag covers      : $(@($out | Where-Object C5).Count)  / $n"
"ALL FIVE           : $(@($out | Where-Object AllFive).Count)  / $n"
""
"--- C3 sub-conditions ---"
"  display name Ukrainian      : $(@($out | Where-Object C3_DnOk).Count) / $n"
"  build-button label Ukrainian: $(@($out | Where-Object C3_BtnTextOk).Count) / $n"
"  tooltip Ukrainian           : $(@($out | Where-Object C3_TipOk).Count) / $n"
"  cameo resolves to our art   : $(@($out | Where-Object C3_CameoOk).Count) / $n"
"  object ButtonImage ours     : $(@($out | Where-Object C3_ObjBtnOk).Count) / $n"
"  object SelectPortrait ours  : $(@($out | Where-Object C3_PortOk).Count) / $n"
""
"--- by kind ---"
$out | Group-Object Kind | ForEach-Object {
  "  {0,-9} n={1,-3} C1={2,-3} C3={3,-3}" -f $_.Name, $_.Count, (@($_.Group | Where-Object C1).Count), (@($_.Group | Where-Object C3).Count)
}
