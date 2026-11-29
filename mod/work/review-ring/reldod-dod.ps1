# reldod-dod.ps1 - evaluate the five Definition-of-Done conditions per faction object.
# READ-ONLY analysis over mod\uk. Writes a CSV into mod\work\review-ring.
$ErrorActionPreference = 'Stop'
$w = 'C:\Users\libby\Default Project'
$Ukr = Join-Path $w 'mod\uk'

$rows = Import-Csv (Join-Path $w 'mod\work\review-ring\reldod-objects.csv')

# ---- CSF lookup (label -> text)
$csf = @{}
foreach ($ln in (Get-Content (Join-Path $w 'mod\work\review-ring\csf-dump.tsv'))) {
  $i = $ln.IndexOf("`t")
  if ($i -lt 1) { continue }
  $k = $ln.Substring(0, $i).Trim()
  if (-not $csf.ContainsKey($k)) { $csf[$k] = $ln.Substring($i + 1) }
}

# ---- MappedImage definitions (name -> texture file)
$mi = @{}
$miPath = Join-Path $Ukr 'Data\INI\MappedImages\HandCreated\UkraineMappedImages.INI'
$cur = ''
foreach ($ln in (Get-Content $miPath)) {
  if ($ln -match '^\s*MappedImage\s+(\S+)') { $cur = $Matches[1]; $mi[$cur] = ''; continue }
  if ($ln -match '^\s*Texture\s*=\s*(\S+)' -and $cur) { $mi[$cur] = $Matches[1]; continue }
}

# ---- base (retail) MappedImage names, to detect "still points at GLA art"
# We cannot read retail INIs wholesale cheaply; instead we detect by prefix convention:
# ours are Ukr*; anything else is inherited base art (or NONE).
function Test-UkrainianImage([string]$n) {
  if ([string]::IsNullOrWhiteSpace($n)) { return $false }
  if ($n -eq 'NONE') { return $false }
  return ($n -match '^Ukr')
}

# ---- model existence (upper-case name -> exists in mod\uk\Art\W3D or base)
$w3dFiles = New-Object System.Collections.Generic.HashSet[string]
$w3dDirs = @((Join-Path $Ukr 'Art\W3D'))
foreach ($d in $w3dDirs) {
  if (Test-Path $d) { Get-ChildItem $d -Filter '*.w3d' | ForEach-Object { [void]$w3dFiles.Add(($_.BaseName).ToUpper()) } }
}

# ---- texture existence
$texFiles = New-Object System.Collections.Generic.HashSet[string]
$texDirs = @((Join-Path $Ukr 'Art\Textures'))
foreach ($d in $texDirs) {
  if (Test-Path $d) { Get-ChildItem $d -File | ForEach-Object { [void]$texFiles.Add(($_.Name).ToUpper()) } }
}

# ---- shipped-version check: is this file identical in the newest snapshot? (condition 5 proxy:
#      "does a tag exist that includes this object's current content")
$verDir = Join-Path $w 'mod\versions'
$latest = @(Get-ChildItem $verDir -Directory | Sort-Object Name)[-1].Name

$out = New-Object System.Collections.Generic.List[object]
foreach ($r in $rows) {
  if (-not $r.Object) { continue }

  # C1 models + textures resolve
  $models = @()
  if ($r.Models) { $models = $r.Models -split ';' | Where-Object { $_ } | Select-Object -Unique }
  $missingModels = @($models | Where-Object { $_ -notmatch '_A\d+$' -and -not $w3dFiles.Contains($_.ToUpper()) })
  $c1 = ($models.Count -gt 0) -and ($missingModels.Count -eq 0)

  # C2 manifest merged: the object block lives in the shipped object layer (not a mod\work fragment)
  $inLayer = Test-Path (Join-Path $Ukr ('Data\INI\Object\' + $r.File))
  $c2 = $inLayer

  # C3 name + tooltip + cameo Ukrainian
  $dnText = ''
  if ($r.DisplayName -match '^OBJECT:(.+)$') { $dnText = $csf[$Matches[1]] }
  $tpText = ''
  if ($r.Tooltip -match '^OBJECT:(.+)$') { $tpText = $csf[$Matches[1]] }
  $nameOk = ($dnText -ne '') -and ($dnText -notmatch 'GLA|Terrorist|Rebel|Scorpion|Marauder|Technica|Jarmen|Quad Cannon|Angry Mob|Hijacker|Saboteur|Bomb Truck|Marauder|Stinger|Palace|Black Market|Arms Dealer|Supply Stash|Tunnel')
  # Ukrainian glyph presence is the real tell
  $hasCyr = ($dnText -match '[\u0400-\u04FF]')
  $tpCyr = ($tpText -match '[\u0400-\u04FF]')
  $cameoOk = Test-UkrainianImage $r.ButtonImage
  $portOk = Test-UkrainianImage $r.SelectPortrait
  $c3 = $nameOk -and $hasCyr -and $tpCyr -and $cameoOk -and $portOk

  # C4 screenshot exists for THIS object: we record 0/NONE - there is no per-object capture index.
  $c4 = 'NO-EVIDENCE'

  # C5 version tag: the file content appears in the latest snapshot
  $snapFile = Join-Path (Join-Path $verDir $latest) ('Data\INI\Object\' + $r.File)
  $tagCovers = $false
  if (Test-Path $snapFile) {
    $h1 = (Get-FileHash $snapFile).Hash
    $h2 = (Get-FileHash (Join-Path $Ukr ('Data\INI\Object\' + $r.File))).Hash
    $tagCovers = ($h1 -eq $h2)
  }
  $c5 = $tagCovers

  [void]$out.Add([pscustomobject]@{
    Object = $r.Object
    Kind = $r.Kind
    File = $r.File
    C1_Models = $c1
    C1_MissingModels = ($missingModels -join ';')
    C2_ManifestMerged = $c2
    C3_DisplayName = $r.DisplayName
    C3_DnText = $dnText
    C3_NameCyrillic = $hasCyr
    C3_TooltipCyrillic = $tpCyr
    C3_ButtonImage = $r.ButtonImage
    C3_ButtonUkr = $cameoOk
    C3_PortraitUkr = $portOk
    C3_All = $c3
    C4_Screenshot = $c4
    C5_TagCovers = $c5
    C5_LatestTag = $latest
    AllFive = ($c1 -and $c2 -and $c3 -and ($c4 -eq 'YES') -and $c5)
  })
}
$out | Export-Csv -Path (Join-Path $w 'mod\work\review-ring\reldod-dod.csv') -NoTypeInformation -Encoding UTF8

"objects evaluated : $($out.Count)"
"C1 models resolve : $(@($out | Where-Object C1_Models).Count)"
"C2 merged         : $(@($out | Where-Object C2_ManifestMerged).Count)"
"C3 name+text+cameo: $(@($out | Where-Object C3_All).Count)"
"C4 screenshot     : $(@($out | Where-Object { $_.C4_Screenshot -eq 'YES' }).Count)"
"C5 tag covers     : $(@($out | Where-Object C5_TagCovers).Count)"
"ALL FIVE          : $(@($out | Where-Object AllFive).Count)"
