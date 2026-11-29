# AD9-buttonlang.ps1 - THE control-bar consistency census.
# For every CommandButton referenced by a build CommandSet, resolve ButtonImage and classify
# its ART LANGUAGE by which texture it actually lives in:
#   GEN-RENDER   -> one of the individual ukr_port_*.tga (128x128 photographic render)
#   STENCIL      -> cell of ukr_ui_cameos.tga (flat stencil sheet)
#   BASE-GAME    -> anything else (retail art still shipping)
# Then print one block PER SCREEN (per CommandSet) so the player-visible mixing is obvious.
$ErrorActionPreference = 'Stop'
$root = 'C:\Users\libby\Default Project'
$ini  = Join-Path $root 'mod\uk\Data\INI\MappedImages\HandCreated\UkraineMappedImages.INI'
$cbF  = Join-Path $root 'mod\uk\Data\INI\CommandButton'
$csF  = Join-Path $root 'mod\uk\Data\INI\CommandSet'

# ---- 1. MappedImage -> texture ----
$imgTex = @{}
$txt = Get-Content $ini
$cur = ''
foreach ($l in $txt) {
  if ($l -match '^\s*MappedImage\s+(\S+)') { $cur = $Matches[1]; $imgTex[$cur] = '' }
  elseif ($l -match '^\s*Texture\s*=\s*(\S+)' -and $cur) { if (-not $imgTex.ContainsKey($cur) -or -not $imgTex[$cur]) { $imgTex[$cur] = $Matches[1] } }
}

# ---- 2. CommandButton -> ButtonImage ----
$btnImg = @{}
$btnObj = @{}
foreach ($f in Get-ChildItem $cbF -File -Filter '*.ini') {
  $t = Get-Content $f.FullName -Raw
  foreach ($m in [regex]::Matches($t, '(?ms)^\s*CommandButton\s+(\S+)\s*$(.*?)^\s*End\s*$')) {
    $name = $m.Groups[1].Value.Trim()
    $body = $m.Groups[2].Value
    $img = ''; $obj = ''
    if ($body -match '(?m)^\s*ButtonImage\s*=\s*(\S+)') { $img = $Matches[1] }
    if ($body -match '(?m)^\s*Object\s*=\s*(\S+)') { $obj = $Matches[1] }
    $btnImg[$name] = $img
    $btnObj[$name] = $obj
  }
}

# ---- 3. classify ----
$genSet = @{}
foreach ($f in Get-ChildItem (Join-Path $root 'mod\uk\Art\Textures') -File -Filter 'ukr_port_*.tga') {
  $genSet[$f.BaseName] = $true
}
$script:genImages = @{}
foreach ($k in $imgTex.Keys) {
  $texBase = [IO.Path]::GetFileNameWithoutExtension($imgTex[$k])
  if ($genSet.ContainsKey($texBase)) { $script:genImages[$k] = $true }
}

function Lang([string]$img) {
  if (-not $img) { return 'NO-IMAGE' }
  if ($script:genImages.ContainsKey($img)) { return 'GEN-RENDER' }
  if ($img -match '^(UkrSU|UkrSA|UkrSN|UkrSS|UkrPortrait_)') { return 'STENCIL' }
  return 'BASE-GAME'
}

# ---- 4. per CommandSet ----
$csRaw = @{}
foreach ($f in Get-ChildItem $csF -File -Filter '*.ini') {
  $t = Get-Content $f.FullName -Raw
  foreach ($m in [regex]::Matches($t, '(?ms)^\s*CommandSet\s+(\S+)\s*$(.*?)^\s*End\s*$')) {
    $name = $m.Groups[1].Value.Trim()
    $slots = @()
    foreach ($sm in [regex]::Matches($m.Groups[2].Value, '(?m)^\s*(\d+)\s*=\s*(\S+)')) {
      $slots += [pscustomobject]@{ Slot=[int]$sm.Groups[1].Value; Btn=$sm.Groups[2].Value }
    }
    $csRaw[$name] = $slots
  }
}

Write-Output '=== PER-SCREEN ART-LANGUAGE CENSUS (build CommandSets only) ==='
$grand = @{}
foreach ($cs in ($csRaw.Keys | Sort-Object)) {
  $slots = $csRaw[$cs] | Sort-Object Slot
  $langs = @{}
  $lines = @()
  foreach ($s in $slots) {
    $img = $btnImg[$s.Btn]
    $L = Lang $img
    $langs[$L] = 1 + $(if ($langs.ContainsKey($L)) { $langs[$L] } else { 0 })
    $lines += ("    [{0,2}] {1,-46} img={2,-28} {3}" -f $s.Slot, $s.Btn, $img, $L)
  }
  $distinct = $langs.Keys | Where-Object { $_ -ne 'NO-IMAGE' }
  $mixed = ($distinct.Count -gt 1)
  $tag = if ($mixed) { '  <<< MIXED LANGUAGES' } else { '' }
  if ($lines.Count -gt 0) {
    Write-Output ''
    Write-Output ("CommandSet $cs   ({0} buttons){1}" -f $slots.Count, $tag)
    $lines | ForEach-Object { Write-Output $_ }
  }
}
