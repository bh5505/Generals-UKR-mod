# reldod-dod4.ps1 - final DoD evaluation with a correct notion of "resolves".
# C1 = every Model= resolves (our tree OR retail base archives) - this is what ORG.md 5.2 condition 1
#      actually asks ("exist and resolve", via CheckSubObjects/ValidateFaction).
# C1b (reported separately, not part of the five) = the model is OUR converted art, not inherited base.
# READ-ONLY.
$ErrorActionPreference = 'Stop'
$w = 'C:\Users\libby\Default Project'
$Ukr = Join-Path $w 'mod\uk'

$rows = Import-Csv (Join-Path $w 'mod\work\review-ring\reldod-objects.csv')
$btns = Import-Csv (Join-Path $w 'mod\work\review-ring\reldod-buttons.csv')

# ---- CSF
$csf = @{}
foreach ($ln in (Get-Content (Join-Path $w 'mod\work\review-ring\csf-dump.tsv'))) {
  $i = $ln.IndexOf("`t"); if ($i -lt 1) { continue }
  $k = $ln.Substring(0, $i).Trim()
  if (-not $csf.ContainsKey($k)) { $csf[$k] = $ln.Substring($i + 1) }
}

# ---- our MappedImages
$mi = New-Object 'System.Collections.Generic.HashSet[string]'
foreach ($ln in (Get-Content (Join-Path $Ukr 'Data\INI\MappedImages\HandCreated\UkraineMappedImages.INI'))) {
  if ($ln -match '^\s*MappedImage\s+(\S+)') { [void]$mi.Add($Matches[1]) }
}

# ---- our W3D
$w3d = New-Object 'System.Collections.Generic.HashSet[string]'
Get-ChildItem (Join-Path $Ukr 'Art\W3D') -Filter '*.w3d' -ErrorAction SilentlyContinue |
  ForEach-Object { [void]$w3d.Add($_.BaseName.ToUpper()) }

# ---- retail W3D (two archives' indexes)
$retail = New-Object 'System.Collections.Generic.HashSet[string]'
foreach ($ix in @('mod\work\index-w3d-gen.txt','mod\work\index-w3dzh.txt')) {
  $p = Join-Path $w $ix
  if (-not (Test-Path $p)) { continue }
  foreach ($ln in (Get-Content $p)) {
    if ($ln -match 'Art\\W3D\\([^\\]+)\.W3D') { [void]$retail.Add($Matches[1].ToUpper()) }
  }
}

$glaWords = '(?i)\b(GLA|Global Liberation|Rebel|Terrorist|Scorpion|Marauder|Technical|Jarmen|Kassad|Thrax|Juhziz|Quad Cannon|Angry Mob|Hijacker|Saboteur|Bomb Truck|Demo Trap|Stinger Site|Palace|Black Market|Arms Dealer|Supply Stash|Tunnel Network|Anthrax|Toxin|Worker)\b'

$verDir = Join-Path $w 'mod\versions'
$latest = @(Get-ChildItem $verDir -Directory | Sort-Object Name)[-1].Name

$out = New-Object System.Collections.Generic.List[object]
foreach ($r in $rows) {
  if (-not $r.Object) { continue }
  if ($r.Kind -eq 'hole') { continue }
  if (-not $r.DisplayName) { continue }

  # ---------- C1: every model resolves
  $models = @()
  if ($r.Models) { $models = @($r.Models -split ';' | Where-Object { $_ } | Select-Object -Unique) }
  $unresolved = New-Object System.Collections.Generic.List[string]
  $inherited  = New-Object System.Collections.Generic.List[string]
  $ours       = New-Object System.Collections.Generic.List[string]
  foreach ($m in $models) {
    $u = $m.ToUpper()
    if ($u -eq 'NONE' -or $u -eq 'NONEART') { continue }   # deliberate "-no model" state
    if ($w3d.Contains($u))       { [void]$ours.Add($m) }
    elseif ($retail.Contains($u)){ [void]$inherited.Add($m) }
    else                         { [void]$unresolved.Add($m) }
  }
  $c1 = ($ours.Count + $inherited.Count) -gt 0 -and $unresolved.Count -eq 0

  # ---------- C2
  $c2 = Test-Path (Join-Path $Ukr ('Data\INI\Object\' + $r.File))

  # ---------- C3
  $dn = ''; if ($r.DisplayName -match '^OBJECT:(.+)$') { $dn = $csf[$Matches[1]] }
  $b = @($btns | Where-Object { $_.Object -eq $r.Object }) | Select-Object -First 1
  $btnText = ''; $btnTip = ''; $btnImg = ''
  if ($b) {
    if ($b.TextLabel     -match '^[^:]+:(.+)$') { $btnText = $csf[$Matches[1]] }
    if ($b.DescriptLabel -match '^[^:]+:(.+)$') { $btnTip  = $csf[$Matches[1]] }
    $btnImg = $b.ButtonImage
  }
  $dnOk      = ($dn -ne '') -and ($dn -notmatch $glaWords)
  $btnTextOk = ($btnText -ne '') -and ($btnText -notmatch $glaWords)
  $btnTipOk  = ($btnTip -ne '') -and ($btnTip -notmatch $glaWords)
  $cameoOk   = ($btnImg -ne '') -and $mi.Contains($btnImg) -and ($btnImg -match '^Ukr')
  $objBtnOk  = ($r.ButtonImage -match '^Ukr') -and $mi.Contains($r.ButtonImage)
  $porOk     = ($r.SelectPortrait -match '^Ukr') -and $mi.Contains($r.SelectPortrait)
  $c3 = $dnOk -and $btnTextOk -and $btnTipOk -and $cameoOk -and $objBtnOk -and $porOk

  # ---------- C4: an in-game screenshot of THIS object that was actually looked at.
  # There is no per-object capture index in the tree; the only certified captures are in
  # mod\work\qa\ (IN-GAME-PROOF.md subjects). Default is NO-EVIDENCE; the report reconciles
  # the handful that ARE covered.
  $c4 = 'NO-EVIDENCE'

  # ---------- C5
  $snap = Join-Path (Join-Path $verDir $latest) ('Data\INI\Object\' + $r.File)
  $c5 = $false
  if (Test-Path $snap) { $c5 = ((Get-FileHash $snap).Hash -eq (Get-FileHash (Join-Path $Ukr ('Data\INI\Object\' + $r.File))).Hash) }

  [void]$out.Add([pscustomobject]@{
    Object = $r.Object; Kind = $r.Kind
    C1 = $c1; C1_Unresolved = ($unresolved -join ';')
    C1_OwnArt = ($ours.Count -gt 0 -and $inherited.Count -eq 0)
    C1_InheritedModels = ($inherited -join ';')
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
"(non-DoD) own converted art, no inherited model : $(@($out | Where-Object C1_OwnArt).Count) / $n"
"(non-DoD) still uses a retail-donor model      : $(@($out | Where-Object { -not $_.C1_OwnArt -and $_.C1 }).Count) / $n"
""
"--- C3 sub-conditions ---"
"  display name ok      : $(@($out | Where-Object C3_DnOk).Count) / $n"
"  build-button label ok: $(@($out | Where-Object C3_BtnTextOk).Count) / $n"
"  tooltip ok           : $(@($out | Where-Object C3_TipOk).Count) / $n"
"  cameo is our art     : $(@($out | Where-Object C3_CameoOk).Count) / $n"
"  object ButtonImage   : $(@($out | Where-Object C3_ObjBtnOk).Count) / $n"
"  object SelectPortrait: $(@($out | Where-Object C3_PortOk).Count) / $n"
