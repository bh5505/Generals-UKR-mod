# Triage-PortraitButtonTheory.ps1
# TEST THE HYPOTHESIS: "each 2x group is a 120x96 portrait + a 60x48 button of the same object,
# which is legitimate retail convention." That hypothesis makes a falsifiable prediction:
# every member of every group must have a DIFFERENT pixel size.
$ErrorActionPreference = 'Stop'
$root = Split-Path $PSScriptRoot -Parent; Set-Location $root
$ini = Join-Path $root 'mod\uk\Data\INI\MappedImages\HandCreated\UkraineMappedImages.INI'
$imgs = @{}; $cur = $null
foreach ($ln in [System.IO.File]::ReadAllLines($ini, [System.Text.Encoding]::UTF8)) {
  if ($ln -match '^\s*MappedImage\s+(\S+)') { $cur = @{ Name = $Matches[1]; Tex = ''; L = 0; T = 0; R = 0; B = 0 }; continue }
  if ($cur) {
    if ($ln -match '^\s*Texture\s*=\s*(\S+)') { $cur.Tex = $Matches[1] }
    if ($ln -match '^\s*Coords\s*=\s*Left:(-?\d+)\s+Top:(-?\d+)\s+Right:(-?\d+)\s+Bottom:(-?\d+)') {
      $cur.L = [int]$Matches[1]; $cur.T = [int]$Matches[2]; $cur.R = [int]$Matches[3]; $cur.B = [int]$Matches[4] }
    if ($ln -match '^\s*End\s*$') { $imgs[$cur.Name] = [pscustomobject]$cur; $cur = $null }
  }
}
$groups = [ordered]@{
  'G1' = @('UkrPortrait_Barracks', 'UkrCap_kazarma_P')
  'G2' = @('UkrPortrait_Himars', 'UkrPortrait_HimarsMobile')
  'G3' = @('UkrPortrait_ControlledMine', 'UkrPortrait_RebuildSite')
  'G4' = @('UkrPortrait_AidDepot', 'UkrCap_aid_P')
  'G5' = @('UkrPortrait_Volunteer', 'UkrPortrait_Mobilisation')
  'G6' = @('UkrSUHeadquarters', 'UkrSUPalace')
  'G7' = @('UkrSNMig', 'UkrSSMigArmor')
  'G8' = @('ukr_sci_repair', 'ukr_act_repair')
  'G9' = @('UkrPortrait_Bober', 'UkrPortrait_ReconDrone', 'UkrPortrait_Liutyi')
}
'=== are the group members different SIZES? (portrait/button theory needs yes) ==='
$sameSizeGroups = 0
foreach ($k in $groups.Keys) {
  $sizes = $groups[$k] | ForEach-Object { $im = $imgs[$_]; '{0}x{1}' -f ($im.R - $im.L), ($im.B - $im.T) } | Sort-Object -Unique
  $verdict = 'DIFFERENT SIZES -> could be a portrait/button pair'
  if ($sizes.Count -eq 1) { $verdict = 'SAME SIZE -> cannot be a portrait/button pair'; $sameSizeGroups++ }
  '{0}  {1,-46} {2}' -f $k, (($sizes) -join ' / '), $verdict
}
''
'groups that are size-matched (theory refuted for these): {0} of {1}' -f $sameSizeGroups, $groups.Count
''
'=== contrast: the REAL portrait/button pairs in this mod ==='
foreach ($p in @(@('UkrCap_kazarma', 'UkrCap_kazarma_P'), @('UkrCap_aid', 'UkrCap_aid_P'), @('UkrCap_cc', 'UkrCap_cc_P'), @('UkrCap_saper', 'UkrCap_saper_P'))) {
  $a = $imgs[$p[0]]; $b = $imgs[$p[1]]
  if (-not $a -or -not $b) { '   {0} -- incomplete' -f ($p -join ' / '); continue }
  '   {0,-16} {1,3}x{2,-3}   {3,-16} {4,3}x{5,-3}   sizes differ: {6}' -f $p[0], ($a.R - $a.L), ($a.B - $a.T),
    $p[1], ($b.R - $b.L), ($b.B - $b.T), (($a.R - $a.L) -ne ($b.R - $b.L))
}
