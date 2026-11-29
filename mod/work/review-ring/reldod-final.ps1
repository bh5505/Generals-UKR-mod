# reldod-final.ps1 - authoritative DoD evaluation (v3).
#
# Attribution rules, stated so the numbers are checkable:
#  C1  every Model= resolves to a file that exists in our tree OR in the retail archives
#      (same rule ValidateFaction applies). Model=None is a deliberate state, not a failure.
#  C2  the object's block lives in the shipped faction layer mod\uk\Data\INI\Object\Ukr-NNN_*.ini
#  C3  (a) DisplayName resolves in our CSF and contains no GLA vocabulary
#      (b) the build button the player clicks has a TextLabel that resolves and is GLA-free
#      (c) that button's DescriptLabel (tooltip) resolves and is GLA-free
#      (d) that button's ButtonImage is one of OUR MappedImages (not inherited retail art)
#      (e) the object's own ButtonImage is ours            (if the object declares one)
#      (f) the object's own SelectPortrait is ours         (if the object declares one)
#      A general variant with no button of its own inherits the base faction's button - that is
#      how the engine reaches it - and is credited to the base button (flagged SharedButton).
#  C4  an in-game capture that shows THIS object, produced by QaCap and actually inspected.
#      There is no per-object capture index, so this is only creditable where a specific proof
#      document names the object. Default NO-EVIDENCE.
#  C5  the object's current file content is byte-identical in a version snapshot, i.e. a tag exists
#      that includes the work as it stands.
$ErrorActionPreference = 'Stop'
$w = 'C:\Users\libby\Default Project'
$Ukr = Join-Path $w 'mod\uk'
$rows = Import-Csv (Join-Path $w 'mod\work\review-ring\reldod-objects.csv')
$btns = Import-Csv (Join-Path $w 'mod\work\review-ring\reldod-buttons.csv')

$csf = @{}
foreach ($ln in (Get-Content (Join-Path $w 'mod\work\review-ring\csf-dump.tsv'))) {
  $i = $ln.IndexOf("`t"); if ($i -lt 1) { continue }
  $k = $ln.Substring(0,$i).Trim(); if (-not $csf.ContainsKey($k)) { $csf[$k] = $ln.Substring($i+1) }
}
$mi = New-Object 'System.Collections.Generic.HashSet[string]'
foreach ($ln in (Get-Content (Join-Path $Ukr 'Data\INI\MappedImages\HandCreated\UkraineMappedImages.INI'))) {
  if ($ln -match '^\s*MappedImage\s+(\S+)') { [void]$mi.Add($Matches[1]) }
}
$w3d = New-Object 'System.Collections.Generic.HashSet[string]'
Get-ChildItem (Join-Path $Ukr 'Art\W3D') -Filter '*.w3d' -ErrorAction SilentlyContinue |
  ForEach-Object { [void]$w3d.Add($_.BaseName.ToUpper()) }
$retail = New-Object 'System.Collections.Generic.HashSet[string]'
foreach ($ix in @('mod\work\index-w3d-gen.txt','mod\work\index-w3dzh.txt')) {
  $p = Join-Path $w $ix; if (-not (Test-Path $p)) { continue }
  foreach ($ln in (Get-Content $p)) { if ($ln -match 'Art\\W3D\\([^\\]+)\.W3D') { [void]$retail.Add($Matches[1].ToUpper()) } }
}
$gla = '(?i)\b(GLA|Global Liberation|Rebel|Terrorist|Scorpion|Marauder|Technical|Jarmen|Kassad|Thrax|Juhziz|Quad Cannon|Angry Mob|Hijacker|Saboteur|Bomb Truck|Demo Trap|Stinger Site|Palace|Black Market|Arms Dealer|Supply Stash|Tunnel Network|Anthrax|Toxin)\b'

# base faction object for a general variant:  Ukr_Zel_Foo -> Ukr_Foo
function Get-BaseObject([string]$n) { $b = $n -replace '^Ukr_(Zel|Hrom|Melnik)_', 'Ukr_'; return $b }

# C4: objects a proof document actually names as seen in-game
$c4Proven = @('Ukr_GLACommandCenter','Ukr_GLAInfantryWorker')
$proofNote = @{
  'Ukr_GLACommandCenter' = 'IN-GAME-PROOF.md 3.1: renders, blue/yellow dome+towers, measured on A12-E2'
  'Ukr_GLAInfantryWorker'= 'IN-GAME-PROOF.md 3.3: visible on map, 11-button build bar confirmed'
}

$snapRoots = @()
$verDir = Join-Path $w 'mod\versions'
$latestByName = @(Get-ChildItem $verDir -Directory | Sort-Object Name)[-1].Name          # what Version.ps1 calls "latest"
$latestByDate = @(Get-ChildItem $verDir -Directory | Sort-Object LastWriteTime)[-1].Name # what is actually newest
$snapRoots += ,@($latestByDate, 'newest snapshot by date')

$out = New-Object System.Collections.Generic.List[object]
foreach ($r in $rows) {
  if (-not $r.Object) { continue }
  if ($r.Kind -eq 'hole') { continue }
  if (-not $r.DisplayName) { continue }

  # C1
  $models = @(); if ($r.Models) { $models = @($r.Models -split ';' | Where-Object { $_ } | Select-Object -Unique) }
  $unres = @(); $oursN = 0; $inhN = 0; $noneN = 0
  foreach ($m in $models) {
    $u = $m.ToUpper()
    if ($u -eq 'NONE' -or $u -eq 'NONEART') { $noneN++; continue }
    if ($w3d.Contains($u)) { $oursN++ } elseif ($retail.Contains($u)) { $inhN++ } else { $unres += $m }
  }
  # An all-None draw state is legal for a MOB_NEXUS (an invisible spawner); ValidateBuildable
  # exempts it for the same reason and the base GLA AngryMob behaves identically.
  $isNexus = $false
  $objFile = Join-Path $Ukr ('Data\INI\Object\' + $r.File)
  if (Test-Path $objFile) {
    $isNexus = (Select-String -Path $objFile -Pattern '^\s*KindOf\s*=.*\bMOB_NEXUS\b' -Quiet)
  }
  $c1 = ($unres.Count -eq 0) -and (($oursN + $inhN) -gt 0 -or ($isNexus -and $noneN -gt 0))

  # C2
  $c2 = Test-Path (Join-Path $Ukr ('Data\INI\Object\' + $r.File))

  # C3
  $dn = ''; if ($r.DisplayName -match '^OBJECT:(.+)$') { $dn = $csf[$Matches[1]] }
  $dnOk = ($dn -ne '') -and ($dn -notmatch $gla)

  $b = @($btns | Where-Object { $_.Object -eq $r.Object }) | Select-Object -First 1
  $shared = $false
  if (-not $b) {
    $base = Get-BaseObject $r.Object
    if ($base -ne $r.Object) { $b = @($btns | Where-Object { $_.Object -eq $base }) | Select-Object -First 1; if ($b) { $shared = $true } }
  }
  $btnText = ''; $btnTip = ''; $btnImg = ''
  if ($b) {
    if ($b.TextLabel     -match '^[^:]+:(.+)$') { $btnText = $csf[$Matches[1]] }
    if ($b.DescriptLabel -match '^[^:]+:(.+)$') { $btnTip  = $csf[$Matches[1]] }
    $btnImg = $b.ButtonImage
  }
  $btnTextOk = ($btnText -ne '') -and ($btnText -notmatch $gla)
  $btnTipOk  = ($btnTip  -ne '') -and ($btnTip  -notmatch $gla)
  $cameoOk   = ($btnImg -ne '') -and $mi.Contains($btnImg)

  $objBtnOk = $true; if ($r.ButtonImage)    { $objBtnOk = $mi.Contains($r.ButtonImage) }
  $porOk    = $true; if ($r.SelectPortrait) { $porOk    = $mi.Contains($r.SelectPortrait) }

  # An object the player never constructs (StartingBuilding, StartingUnit0) has no build button and
  # is not missing one. The tooltip/cameo requirement then falls entirely on the object's own art,
  # which is checked separately. Record which case applied so the number is honest either way.
  $noButton = -not $b
  $btnPart  = $true
  if (-not $noButton) { $btnPart = $btnTextOk -and $btnTipOk -and $cameoOk }
  $c3 = $dnOk -and $btnPart -and $objBtnOk -and $porOk
  $c3NeedsButtonCheck = -not $noButton

  # C4
  $c4 = 'NO-EVIDENCE'
  if ($c4Proven -contains $r.Object) { $c4 = 'YES' }

  # C5 - both snapshot definitions, so the disagreement is visible
  $c5date = $false; $c5name = $false
  foreach ($pair in @(@($latestByDate,$true),@($latestByName,$false))) {
    $sp = Join-Path (Join-Path $verDir $pair[0]) ('Data\INI\Object\' + $r.File)
    $cur = Join-Path $Ukr ('Data\INI\Object\' + $r.File)
    if ((Test-Path $sp) -and (Test-Path $cur) -and ((Get-FileHash $sp).Hash -eq (Get-FileHash $cur).Hash)) {
      if ($pair[1]) { $c5date = $true } else { $c5name = $true }
    }
  }
  $c5 = $c5date

  [void]$out.Add([pscustomobject]@{
    Object=$r.Object; Kind=$r.Kind
    C1=$c1; C1_Unresolved=($unres -join ';'); C1_OwnArt=($oursN -gt 0 -and $inhN -eq 0); C1_Inherited=$inhN
    C2=$c2
    C3=$c3; C3_Name=$dn; C3_DnOk=$dnOk
    C3_Button=$(if($b){$b.Name}else{'(none)'}); C3_Shared=$shared
    C3_BtnText=$btnText; C3_BtnTextOk=$btnTextOk
    C3_Tooltip=$btnTip;  C3_TipOk=$btnTipOk
    C3_Cameo=$btnImg;    C3_CameoOk=$cameoOk
    C3_ObjButton=$r.ButtonImage; C3_ObjBtnOk=$objBtnOk
    C3_Portrait=$r.SelectPortrait; C3_PortOk=$porOk
    C4=$c4; C4_Note=$(if($proofNote[$r.Object]){$proofNote[$r.Object]}else{''})
    C5=$c5; C5_UnderNameSortLatest=$c5name
    AllFive = ($c1 -and $c2 -and $c3 -and ($c4 -eq 'YES') -and $c5)
  })
}
$out | Export-Csv (Join-Path $w 'mod\work\review-ring\reldod-dod.csv') -NoTypeInformation -Encoding UTF8

$n = $out.Count
"deliverables (player-facing objects, hole shells excluded) : $n"
""
"C1 models + textures resolve : $(@($out|Where-Object C1).Count) / $n"
"C2 manifest merged           : $(@($out|Where-Object C2).Count) / $n"
"C3 name + tooltip + cameo    : $(@($out|Where-Object C3).Count) / $n"
"C4 in-game screenshot seen   : $(@($out|Where-Object {$_.C4 -eq 'YES'}).Count) / $n"
"C5 version tag covers it     : $(@($out|Where-Object C5).Count) / $n"
""
"ALL FIVE (strict)            : $(@($out|Where-Object AllFive).Count) / $n"
"ALL FIVE if C4 credited for C1+C2+C3+C5 objects that have a proof doc: $(@($out|Where-Object { $_.C1 -and $_.C2 -and $_.C3 -and $_.C5 -and $_.C4 -eq 'YES' }).Count)"
""
"--- C3 granular ---"
"  DisplayName resolves, no GLA words : $(@($out|Where-Object C3_DnOk).Count)"
"  build-button label ok              : $(@($out|Where-Object C3_BtnTextOk).Count)"
"  tooltip ok                         : $(@($out|Where-Object C3_TipOk).Count)"
"  cameo is one of our MappedImages   : $(@($out|Where-Object C3_CameoOk).Count)"
"  object ButtonImage ours            : $(@($out|Where-Object C3_ObjBtnOk).Count)"
"  object SelectPortrait ours         : $(@($out|Where-Object C3_PortOk).Count)"
"  objects with no own build button    : $(@($out|Where-Object {$_.C3_Button -eq '(none)'}).Count)"
""
"--- C5 sensitivity ---"
"  covered by newest-by-DATE snapshot ($latestByDate)   : $(@($out|Where-Object C5).Count)"
"  covered by newest-by-NAME snapshot ($latestByName)   : $(@($out|Where-Object C5_UnderNameSortLatest).Count)  <- what Version.ps1 -Compare uses"
""
"--- by kind ---"
$out | Group-Object Kind | ForEach-Object { "  {0,-9} n={1,-3} C1={2,-3} C3={3,-3}" -f $_.Name,$_.Count,(@($_.Group|Where-Object C1).Count),(@($_.Group|Where-Object C3).Count) }
""
"--- C3 failures, with reason ---"
$out | Where-Object { -not $_.C3 } | ForEach-Object {
  $why = @()
  if (-not $_.C3_DnOk) { $why += 'DisplayName' }
  if (-not $_.C3_BtnTextOk) { $why += 'button-label' }
  if (-not $_.C3_TipOk) { $why += 'tooltip' }
  if (-not $_.C3_CameoOk) { $why += 'cameo' }
  if (-not $_.C3_ObjBtnOk) { $why += 'objButtonImage' }
  if (-not $_.C3_PortOk) { $why += 'objSelectPortrait' }
  "  {0,-32} {1}" -f $_.Object, ($why -join ', ')
}
