# Build-GrokManualBrief.ps1 - the deliverable the user uploads to Grok by hand.
# Covers ONLY what cannot be fixed here: genuinely blank sheets + flat UI cells.
$ErrorActionPreference = 'Stop'
$root = 'C:\Users\libby\Default Project'
$flat = Import-Csv (Join-Path $root 'mod\work\art\flat-cells-audit.csv')
$sheets = Import-Csv (Join-Path $root 'mod\work\art\sheet-audit.csv')

$sb = New-Object System.Text.StringBuilder
[void]$sb.AppendLine('# UkraineMod - FINAL ART PACK')
[void]$sb.AppendLine('')
[void]$sb.AppendLine('You produced art for a Ukrainian faction mod for Command & Conquer Generals Zero Hour.')
[void]$sb.AppendLine('Your previous rounds were excellent: 63 images came back as real illustrated art at')
[void]$sb.AppendLine('120-209 distinct colours, which matches or beats the retail game''s own art.')
[void]$sb.AppendLine('')
[void]$sb.AppendLine('This pack closes the remaining gaps. There are two groups:')
[void]$sb.AppendLine('')
[void]$sb.AppendLine('- **GROUP A: cells that are COMPLETELY BLANK in the shipped game** - the sheet is one')
[void]$sb.AppendLine('  solid colour, so the player sees empty squares. Highest priority.')
[void]$sb.AppendLine('- **GROUP B: cells that exist but are too flat** - 1 to 19 colours, they read as')
[void]$sb.AppendLine('  silhouettes rather than illustrations.')
[void]$sb.AppendLine('')
[void]$sb.AppendLine('## THE HOUSE STYLE (already proven by YOUR previous output)')
[void]$sb.AppendLine('')
[void]$sb.AppendLine('Look at what you did well and repeat it:')
[void]$sb.AppendLine('')
[void]$sb.AppendLine('- Illustrated, not photographic. Painted-illustration look, like a strategy game''s')
[void]$sb.AppendLine('  unit portrait from the 2000s.')
[void]$sb.AppendLine('- **Strong tonal modelling**: every object needs a lit face, a mid tone, and a shadowed')
[void]$sb.AppendLine('  face. Never one flat fill.')
[void]$sb.AppendLine('- **A ground plane**: a thin horizon with a lighter band above it so the subject sits on')
[void]$sb.AppendLine('  something. Not floating on flat black.')
[void]$sb.AppendLine('- **One light direction**: upper-left highlights, lower-right shadow.')
[void]$sb.AppendLine('- **Ukrainian accents**: yellow #FFD500 and blue #0057B7 on trim, insignia or a small')
[void]$sb.AppendLine('  flag. They are what makes it read as ours.')
[void]$sb.AppendLine('- Dark olive/khaki base tones for military hardware: #14160f, #20241c, #3d4338,')
[void]$sb.AppendLine('  #4a5240, #59614d, #6b7a5a, #7d8a6c, #8fa476.')
[void]$sb.AppendLine('- Detail lines in #cfd4c4.')
[void]$sb.AppendLine('')
[void]$sb.AppendLine('**Target: 100+ distinct colours per icon.** Anything under 40 will be visibly worse')
[void]$sb.AppendLine('than the rest of the set.')
[void]$sb.AppendLine('')

# ---------------- GROUP A: blank sheets ----------------
[void]$sb.AppendLine('---')
[void]$sb.AppendLine('')
[void]$sb.AppendLine('## GROUP A - BLANK IN GAME, top priority')
[void]$sb.AppendLine('')

$blankUi = $sheets | Where-Object { $_.Colours -le 2 -and $_.Name -match 'ui|sci' }
[void]$sb.AppendLine('### A1. THE SCIENCE PURCHASE PANEL - 30 icons, 60x48 each')
[void]$sb.AppendLine('')
[void]$sb.AppendLine('**This is the single most important item in this pack.** The entire science purchase')
[void]$sb.AppendLine('screen shows blank squares right now. Every icon below is invisible in game.')
[void]$sb.AppendLine('')
[void]$sb.AppendLine('These are the "generals powers" a player buys at rank 1, 3 and 8. Each should depict')
[void]$sb.AppendLine('what the purchase gives you:')
[void]$sb.AppendLine('')
$sciMap = @(
  @('ukr_sci_recon','a small reconnaissance drone in flight, camera pod visible, seen from slightly below'),
  @('ukr_sci_territorial','a militia soldier in winter kit, rifle at the ready, three-quarter view'),
  @('ukr_sci_salvage','a recovery crew hand-lifting a tank track section, tools visible'),
  @('ukr_sci_motorpool','a vehicle workshop bay with a hull on blocks, welding sparks'),
  @('ukr_sci_fpv','a small quadcopter FPV drone seen head-on, battery and camera lens visible, red arming light'),
  @('ukr_sci_fibre','a coil of fibre-optic cable spooling off a drone tail, strands catching light'),
  @('ukr_sci_relay','a field radio relay mast with a dish and cable run, sandbags at the base'),
  @('ukr_sci_artillery','a towed howitzer barrel elevated, breech open, shells stacked beside it'),
  @('ukr_sci_spg','a self-propelled gun on tracks, barrel raised, exhaust haze'),
  @('ukr_sci_ammo','a stack of ammunition crates with shells standing upright, stencilled markings'),
  @('ukr_sci_armour','a soldier''s torso in a plate carrier with ceramic plates visible, kit pouches'),
  @('ukr_sci_ew','an electronic-warfare backpack antenna array, cables, a soldier''s shoulder silhouette'),
  @('ukr_sci_counterbattery','an anti-aircraft gun turret with a rotating radar dish, muzzle raised'),
  @('ukr_sci_repair1','a wrench over a vehicle engine block, bolts and a jerrycan nearby'),
  @('ukr_sci_repair2','a field workshop bench with a welding torch arcing, sparks'),
  @('ukr_sci_repair3','a recovery vehicle crane lifting a damaged hull, chains taut'),
  @('ukr_sci_himars','a rocket-artillery launcher pod elevated at an angle, six tubes visible'),
  @('ukr_sci_air','a fighter jet in three-quarter view, canopy glinting, missile under the wing'),
  @('ukr_sci_deep2','a long-range strike drone with straight wings, seen from below against a dusk sky'),
  @('ukr_sci_mobilise','a column of three soldiers advancing, one raising an arm forward, dust at their feet')
)
foreach ($s in $sciMap) {
  [void]$sb.AppendLine('- **' + $s[0] + '** (60x48): ' + $s[1])
}
[void]$sb.AppendLine('')
[void]$sb.AppendLine('Any additional `ukr_sci_*` names already in the game may be ignored; the 20 above are the')
[void]$sb.AppendLine('ones a player actually sees.')
[void]$sb.AppendLine('')

[void]$sb.AppendLine('### A2. THE FOUR UPGRADE ICONS - 60x48 each')
[void]$sb.AppendLine('')
[void]$sb.AppendLine('These are Palace upgrades. Right now their sheet is entirely blank.')
[void]$sb.AppendLine('')
$upgMap = @(
  @('ukr_upg2_coats','a winter parka hanging or worn, hood up, quilted body, a Ukrainian flag patch on the sleeve'),
  @('ukr_upg2_roofcages','a building roof seen at an angle, welded steel anti-drone cage framework over it, sandbags at the parapet'),
  @('ukr_upg2_netpaint','camouflage netting draped over a vehicle or position, paint can and brush at the base'),
  @('ukr_upg2_vehiclecages','a light vehicle hull with welded slat-armour cages over the cab and doors, seen three-quarter')
)
foreach ($u in $upgMap) {
  [void]$sb.AppendLine('- **' + $u[0] + '** (60x48): ' + $u[1])
}
[void]$sb.AppendLine('')

[void]$sb.AppendLine('### A3. FOUR CAPTURE CELLS - two sizes each')
[void]$sb.AppendLine('')
[void]$sb.AppendLine('These are real in-game photographs of the player''s own buildings, used as menu art.')
[void]$sb.AppendLine('They are currently blank. Draw them as illustrations of the same buildings.')
[void]$sb.AppendLine('')
[void]$sb.AppendLine('- **UkrShotB_CC** (60x48) and **UkrShotP_CC** (120x96): the Ukraine Command Post - a')
[void]$sb.AppendLine('  blue-and-yellow domed headquarters with corner towers and a tryzub emblem')
[void]$sb.AppendLine('- **UkrShotB_Hole** (60x48) and **UkrShotP_Hole** (120x96): a destroyed building')
[void]$sb.AppendLine('  footprint - rubble, broken foundation, a few standing wall fragments')
[void]$sb.AppendLine('')

# ---------------- GROUP B: flat UI cells ----------------
[void]$sb.AppendLine('---')
[void]$sb.AppendLine('')
[void]$sb.AppendLine('## GROUP B - FLAT, need proper illustrations')
[void]$sb.AppendLine('')

$cbFlat = $flat | Where-Object { $_.Tex -match 'cb_small' }
if ($cbFlat) {
  [void]$sb.AppendLine('### B1. CONTROL-BAR BUTTON SET - ' + $cbFlat.Count + ' cells')
  [void]$sb.AppendLine('')
  [void]$sb.AppendLine('Small chrome buttons along the bottom of the screen. They are currently solid-colour')
  [void]$sb.AppendLine('squares. Each needs a readable glyph on a dark steel plate with a bevelled edge.')
  [void]$sb.AppendLine('')
  [void]$sb.AppendLine('Naming pattern: base name is the enabled state; `_H` = highlighted, `_P` = pushed,')
  [void]$sb.AppendLine('`_I` = disabled (draw it desaturated and darker).')
  [void]$sb.AppendLine('')
  $glyphs = @{
    'Options'  = 'a gear/cog'
    'Chat'     = 'an envelope'
    'Beacon'   = 'a signal flag on a pole'
    'Worker'   = 'a hard hat'
    'General'  = 'a five-pointed star with a tryzub inside'
    'UAttack'  = 'crossed arrows pointing forward'
    'MinMax'   = 'a chevron pointing up (and down for TglDn)'
    'Queue'    = 'a stacked list icon'
    'EmptyFrame' = 'an empty selection frame with corner marks'
  }
  foreach ($c in $cbFlat) {
    $base = $c.Name -replace '^UkrCB_','' -replace '_[HPI]$',''
    $g = if ($glyphs.ContainsKey($base)) { $glyphs[$base] } else { 'a simple military pictogram matching the name' }
    [void]$sb.AppendLine('- **' + $c.Name + '** (' + $c.W + 'x' + $c.H + '): ' + $g)
  }
  [void]$sb.AppendLine('')
}

$trayFlat = $flat | Where-Object { $_.Tex -match 'tray' }
if ($trayFlat) {
  [void]$sb.AppendLine('### B2. POWERS SHORTCUT-BAR TRAY')
  [void]$sb.AppendLine('')
  [void]$sb.AppendLine('A vertical steel tray down the right edge of the screen, with 11 button cells inset')
  [void]$sb.AppendLine('into it. See the exact sizes below.')
  [void]$sb.AppendLine('')
  foreach ($t in $trayFlat) {
    [void]$sb.AppendLine('- **' + $t.Name + '** (' + $t.W + 'x' + $t.H + '): ' + $(if ($t.Name -match 'Small') { 'a single button cell - dark steel fill, blue frame, four yellow corner rivets, empty centre (the power icon draws over it)' } else { 'the tray column - dark steel with a flag-blue band and yellow hairline at the top, hairline seams marking the button slots' }))
  }
  [void]$sb.AppendLine('')
}

[void]$sb.AppendLine('### B3. LOBBY SIDE ICON')
[void]$sb.AppendLine('')
$gi = $flat | Where-Object { $_.Tex -match 'gameinfo' }
if ($gi) { [void]$sb.AppendLine('- **UkrCB_Gameinfo** (24x22): the small faction medallion shown in the multiplayer lobby player list. A tryzub on a blue field, legible at 24 pixels.') }
[void]$sb.AppendLine('')

# ---------------- technical ----------------
[void]$sb.AppendLine('---')
[void]$sb.AppendLine('')
[void]$sb.AppendLine('## TECHNICAL REQUIREMENTS - non-negotiable')
[void]$sb.AppendLine('')
[void]$sb.AppendLine('- **Exact pixel size per file**, as listed above. These are pasted into a fixed sprite')
[void]$sb.AppendLine('  grid at exact coordinates; a wrong size cannot be corrected later.')
[void]$sb.AppendLine('- **Opaque background.** No transparency, no white margin, no drop shadow outside the')
[void]$sb.AppendLine('  cell bounds.')
[void]$sb.AppendLine('- **No text, no labels, no borders, no frames** in the image itself.')
[void]$sb.AppendLine('- **PNG format**, one file per name, filename exactly as listed (case-sensitive,')
[void]$sb.AppendLine('  including the `ukr_` or `Ukr` prefix).')
[void]$sb.AppendLine('- Put them all in one zip.')
[void]$sb.AppendLine('')
[void]$sb.AppendLine('## DEFINITION OF DONE')
[void]$sb.AppendLine('')
[void]$sb.AppendLine('- Every file listed exists, at its stated size, with 100+ distinct colours.')
[void]$sb.AppendLine('- The set looks like ONE family: same light direction, same palette weight, same')
[void]$sb.AppendLine('  illustration density as your earlier portraits.')
[void]$sb.AppendLine('- Nothing is flat, blank, or a single silhouette fill.')
[void]$sb.AppendLine('')

$out = Join-Path $root 'FOR REVIEW\GROK-FINAL-PACK.md'
[System.IO.File]::WriteAllText($out, $sb.ToString(), [System.Text.UTF8Encoding]::new($false))
'wrote: ' + $out
'   size: ' + [math]::Round((Get-Item $out).Length/1KB) + ' KB'
'   science icons listed: ' + $sciMap.Count
'   upgrade icons listed: 4'
'   capture cells listed: 4'
'   chrome cells listed: ' + $cbFlat.Count
'   tray cells listed: ' + $trayFlat.Count