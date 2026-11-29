# ART-FixGeneralButtons.ps1 - replace the five-pointed star in the Command Bar GENERAL button
# cells of ukr_cb_small.tga with the tryzub.
#
# WHY THIS IS SEPARATE FROM THE ROUNDEL FIX
#   The in-match capture (mod\work\qa\captures\round7\r7-24-inmatch-unit-select.png, 08:47:37,
#   build v2.26) shows a filled WHITE five-pointed star in the Command Bar. That star is NOT
#   ukr_cb_logo.tga and NOT ukr_ui_factionpage.tga - both of which carry a GOLD star inside a
#   roundel. It is the General button, whose atlas cell is ukr_cb_small.tga:
#       UkrCB_General    137,65..202,94   gold star on a dark bevelled plate   (idle)
#       UkrCB_General_H  205,65..270,94   WHITE star on blue-grey + gold stripe (hot = the capture)
#       UkrCB_General_P  273,65..338,94   white star on a pressed plate
#       UkrCB_General_I  341,65..406,94   dim star on a disabled plate
#   Fixing only the two named roundel files leaves this one on screen for every second of
#   every match - the exact failure the brief warned about.
#
# The four states must stay DISTINCT: the UI reads idle/hot/pressed/disabled from them. So each
# cell keeps its own plate, its own glyph ink (sampled from that cell's own star) and its own
# stripe; only the device silhouette changes.
param(
  [string]$Src = '',
  [string]$OutDir = '',
  [switch]$DryRun
)
$ErrorActionPreference = 'Stop'
$ROOT = 'C:\Users\libby\Default Project'
if (-not $Src) { $Src = Join-Path $ROOT 'mod\uk\Art\Textures\ukr_cb_small.tga' }
$tool = Join-Path $ROOT 'tools\ART-TryzubDevice.ps1'
$tmpRoot = Join-Path $ROOT ('mod\work\artdir\genbtn_' + [guid]::NewGuid().ToString('N').Substring(0,8))
New-Item -ItemType Directory -Force -Path $tmpRoot | Out-Null

# cell rects from mod\uk\Data\INI\MappedImages\HandCreated\UkraineMappedImages.INI
$cells = @(
  @{ Name='UkrCB_General';   L=137; T=65; R=202; B=94 },
  @{ Name='UkrCB_General_H'; L=205; T=65; R=270; B=94 },
  @{ Name='UkrCB_General_P'; L=273; T=65; R=338; B=94 },
  @{ Name='UkrCB_General_I'; L=341; T=65; R=406; B=94 }
)

$work = Join-Path $tmpRoot 'cell.tga'
Copy-Item $Src $work -Force
foreach ($c in $cells) {
  $rect = ('{0},{1},{2},{3}' -f $c.L,$c.T,$c.R,$c.B)
  Write-Output ""
  Write-Output ("---- {0}  cell {1}" -f $c.Name, $rect)
  $args = @(
    '-File', $tool, '-File', $work,
    '-Cell', $rect,
    '-GlyphScale', '1.10',
    '-Bold', '1',
    '-RimPx', '1.6',
    '-GlyphColor', 'cellink'
  )
  if ($DryRun) { $args += '-DryRun' }
  & powershell -NoProfile -ExecutionPolicy Bypass @args 2>&1 |
    Where-Object { $_ -match 'device |glyph |rim drawn|painted|hole |divider|plate|ink |WROTE|error|cannot|Exception' } |
    ForEach-Object { '   ' + $_ }
}

if ($DryRun) { Write-Output "DRY RUN - working copy left at $work"; return }
$out = if ($OutDir) { Join-Path $OutDir 'ukr_cb_small.tga' } else { $Src }
Copy-Item $work $out -Force
Write-Output ""
Write-Output ("WROTE {0}  {1} bytes" -f $out,(Get-Item $out).Length)
Write-Output ("intermediates: {0}" -f $tmpRoot)
