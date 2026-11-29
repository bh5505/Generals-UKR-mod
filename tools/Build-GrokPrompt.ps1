# Build-GrokPrompt.ps1 - produce ONE file the user drops into Grok (or any image AI)
# that contains: the design language, the palette, the exact list of every image needed
# with subject + size, the technical requirements, and the reference SVGs inline.
$ErrorActionPreference = 'Stop'
$root = 'C:\Users\libby\Default Project'

# ---------- 1. parse the MappedImage inventory ----------
$hc = Join-Path $root 'mod\uk\Data\INI\MappedImages\HandCreated\UkraineMappedImages.INI'
$lines = [System.IO.File]::ReadAllLines($hc, [System.Text.Encoding]::UTF8)
$imgs = @(); $cur = $null
for ($i = 0; $i -lt $lines.Count; $i++) {
  if ($lines[$i] -match '^\s*MappedImage\s+(\S+)') { $cur = @{ Name = $matches[1]; Tex = ''; L = 0; T = 0; R = 0; B = 0 }; continue }
  if ($cur) {
    if ($lines[$i] -match '^\s*Texture\s*=\s*(\S+)') { $cur.Tex = $matches[1] }
    if ($lines[$i] -match '^\s*Coords\s*=\s*Left:(-?\d+)\s+Top:(-?\d+)\s+Right:(-?\d+)\s+Bottom:(-?\d+)') {
      $cur.L = [int]$matches[1]; $cur.T = [int]$matches[2]; $cur.R = [int]$matches[3]; $cur.B = [int]$matches[4]
    }
    if ($lines[$i] -match '^\s*End\s*$') { $imgs += $cur; $cur = $null }
  }
}

# ---------- 2. what uses each image (build what / upgrade what) ----------
$usage = @{}
foreach ($f in (Get-ChildItem (Join-Path $root 'mod\uk\Data\INI\Object') -Filter 'Ukr-*.ini')) {
  $owner = $f.BaseName -replace '^Ukr-\d+_',''
  foreach ($m in (Select-String -Path $f.FullName -Pattern '(?:ButtonImage|SelectPortrait)\s*=\s*(\S+)')) {
    $n = $m.Matches[0].Groups[1].Value
    if (-not $usage.ContainsKey($n)) { $usage[$n] = @() }
    if ($usage[$n] -notcontains $owner) { $usage[$n] += $owner }
  }
}
$btn = Join-Path $root 'mod\uk\Data\INI\CommandButton\UkraineHandwrittenButtons.ini'
$all = [System.IO.File]::ReadAllLines($btn)
foreach ($m in (Select-String -Path $btn -Pattern 'ButtonImage\s*=\s*(\S+)')) {
  $n = $m.Matches[0].Groups[1].Value
  $btnName = ''
  $ln = $m.LineNumber
  for ($j = $ln; $j -gt 0 -and $j -gt ($ln - 12); $j--) { if ($all[$j-1] -match '^CommandButton\s+(\S+)') { $btnName = $matches[1]; break } }
  if (-not $usage.ContainsKey($n)) { $usage[$n] = @() }
  if ($usage[$n] -notcontains $btnName) { $usage[$n] += $btnName }
}

# ---------- 3. group by sheet, compute cell positions, and derive subjects ----------
$sheets = $imgs | Group-Object Tex
$groups = @{}
foreach ($sh in $sheets) {
  $texName = $sh.Name
  $w = 512; $h = 512
  if ($texName -match 'portrait') { $w = 1024; $h = 1024 }
  $list = @()
  foreach ($im in $sh.Group) {
    $cw = $im.R - $im.L; $ch = $im.B - $im.T
    $col = [int]([Math]::Floor($im.L / ($cw + 2)))
    $row = [int]([Math]::Floor($im.T / ($ch + 2)))
    $what = if ($usage.ContainsKey($im.Name)) { ($usage[$im.Name] | Select-Object -First 3) -join ', ' } else { '(not referenced by any current button or object)' }
    $list += [pscustomobject]@{
      Name = $im.Name; W = $cw; H = $ch
      Col = $col; Row = $row
      What = $what
    }
  }
  $groups[$texName] = @{ W = $w; H = $h; Items = $list }
}

# ---------- 4. read the reference SVGs ----------
$svgs = @()
foreach ($s in (Get-ChildItem (Join-Path $root 'proposal\art') -Filter '*.svg')) {
  $svgs += @{ Name = $s.BaseName; Content = [System.IO.File]::ReadAllText($s.FullName) }
}

# ---------- 5. build the markdown document ----------
$sb = New-Object System.Text.StringBuilder
[void]$sb.AppendLine(@'
# UkraineMod ? Icon & Portrait Production Brief

You are producing every icon and portrait for a Ukrainian faction mod for the 2003 RTS game
"Command & Conquer Generals: Zero Hour". The game renders icons at small sizes (60?48 and
120?96 pixels) inside a dark military UI. Your images will be cut into sprite sheets and
shipped exactly as provided ? so **follow the size and format rules exactly**.

## THE DESIGN LANGUAGE (this is not negotiable ? it is the project's established style)

Study the reference SVGs embedded at the bottom of this document. They define the look:

- **Flat, geometric, stencil-style illustrations** ? not photorealistic, not painterly
- **Dark olive/khaki palette** for the subject silhouettes (military hardware tones):
  #14160f, #20241c, #3d4338, #4a5240, #59614d, #6b7a5a, #7d8a6c, #8fa476
- **One accent colour per icon**, used sparingly: #FFD500 (Ukrainian yellow), #c0392b (red),
  #0057B7 (Ukrainian blue), #9fb4d8 (steel blue)
- **Near-white detail lines**: #cfd4c4 (for cockpit glass, highlights, edge definition)
- **Dark olive background plate**: #1a1e16 or similar, NOT transparent, NOT white
- **Thick, clean silhouettes** ? the subject must be readable as a shape at 60?48 px
- **One focal element per icon** ? a drone, a tank, a radar dish, a person. Do not crowd.
- **No text, no labels, no watermarks, no borders, no frames** in the image itself

## TECHNICAL REQUIREMENTS

| What | Size | Format | Notes |
|---|---|---|---|
| Build-bar cameo | 60?48 px | PNG or TGA | landscape, will be scaled 1:1 in-game |
| Science/upgrade icon | 60?48 px | PNG or TGA | same UI slot as cameos |
| Unit portrait | 120?96 px | PNG or TGA | larger, shown in the side panel |
| General portrait | 120?96 px | PNG or TGA | hero/painted style acceptable |

- **PNG preferred.** No compression artifacts. No interlacing.
- **Opaque background** (the dark olive plate) ? do NOT use transparency; the game's UI
  draws the background itself and transparent icons look broken.
- **Pixel-perfect edges** ? no anti-aliasing blur at the silhouette boundary.
- **Deliver at exactly the stated size.** Do not upscale, do not pad.

## THE IMAGES NEEDED

Every image below is a cell in a sprite sheet. The "Used by" line tells you what the icon
represents in the game so you can draw the right subject.

'@)

foreach ($texName in ($groups.Keys | Sort-Object)) {
  $g = $groups[$texName]
  $sheetLabel = switch -Wildcard ($texName) {
    '*cameos*' { 'BUILD-BAR CAMEOS (60?48 each)' }
    '*sci60*'  { 'SCIENCE & UPGRADE ICONS (60?48 each)' }
    '*upg60*'  { 'UPGRADE ICONS (60?48 each)' }
    '*portraits*' { 'UNIT PORTRAITS (120?96 each)' }
    default { $texName.ToUpper() }
  }
  [void]$sb.AppendLine("`n## $sheetLabel")
  [void]$sb.AppendLine("`nSprite sheet: **$texName** ($($g.W)?$($g.H) px) -- $($g.Items.Count) cells")
  [void]$sb.AppendLine('')
  foreach ($im in ($g.Items | Sort-Object { $_.Row * 100 + $_.Col })) {
    [void]$sb.AppendLine("- **$($im.Name)** -- $($im.W)?$($im.H) px, sheet pos row $($im.Row) col $($im.Col)")
    [void]$sb.AppendLine("  Used by: $($im.What)")
  }
}

[void]$sb.AppendLine(@'

## SUBJECT GUIDE (what each category represents)

- **Cameos prefixed `UkrSU`/`UkrSA`/`UkrSN`/`UkrSS`**: these are building and unit icons.
  The name after the prefix tells you the subject (e.g. `UkrSUBarracks` = barracks building,
  `UkrSUScorpion` = T-72 tank, `UkrSUWorker` = combat engineer).
- **`ukr_sci_*`**: science/purchase icons. The suffix tells you the subject:
  `recon` = aerial drone, `salvage` = mechanics/wrecking, `motorpool` = vehicle factory,
  `fpv` = small quadcopter drone, `fibre` = fibre-optic cable, `ammo` = ammunition,
  `armour` = body armour, `ew` = electronic warfare antenna, `counterbattery` = anti-artillery,
  `repair` = wrench/repair, `himars` = rocket artillery, `air` = fighter jet,
  `territorial` = militia soldier, `relay` = radio relay, `spg` = self-propelled gun,
  `deep2`/`deepstrike` = long-range strike drone, `mobilise` = mobilisation order.
- **`ukr_upg_*` / `ukr_upg2_*`**: upgrade icons. `ap` = anti-armour rounds, `armour` = body
  armour, `cbt` = counter-battery, `fibre` = fibre-optic, `mig` = fighter jet, `salvage` = salvage,
  `coats` = winter coat, `netpaint` = camouflage net, `roofcages` = welded roof cage, `cages` = slat cage.
- **`UkrPortrait_*`**: unit portraits at 120?96. The suffix names the unit
  (e.g. `UkrPortrait_Strilets` = rifleman, `UkrPortrait_T72` = T-72 tank crew).

## REFERENCE SVGs (the exact files the user approved)

These are embedded as raw SVG source. Render them mentally ? they ARE the target style.
If your output does not look like a sibling of these, it will be rejected.

'@)

foreach ($s in $svgs) {
  [void]$sb.AppendLine("### Reference: $($s.Name)")
  [void]$sb.AppendLine('```svg')
  [void]$sb.AppendLine($s.Content.Trim())
  [void]$sb.AppendLine('```')
  [void]$sb.AppendLine('')
}

[void]$sb.AppendLine(@'
## SUMMARY COUNT

Deliver every image listed above. If a cell says "(not referenced by any current button or
object)", it is reserved for future content ? produce it anyway with your best guess at the
subject from the name. Missing cells will be filled with a placeholder, which is what the
user hates.

## WHAT "GOOD" LOOKS LIKE

The four reference SVGs are the floor. Your output should be a sibling of those: same palette
discipline, same silhouette weight, same background plate treatment. If you find yourself
drawing thin stick figures or empty outlines, you have gone wrong ? go back to the references.
'@)

$outFile = Join-Path $root 'FOR REVIEW\GROK-BRIEF.md'
[System.IO.File]::WriteAllText($outFile, $sb.ToString(), [System.Text.UTF8Encoding]::new($false))
'wrote: ' + $outFile
'   size: ' + [math]::Round((Get-Item $outFile).Length/1KB) + ' KB'
'   sheets: ' + $groups.Keys.Count
$groups.GetEnumerator() | ForEach-Object { '   ' + $_.Key + ': ' + $_.Value.Items.Count + ' cells' }