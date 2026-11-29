# Build-GrokRound2.ps1 - follow-up brief: exactly the cells that came back flat.
# ASCII ONLY (project rule: PS 5.1 chokes on non-ASCII in double-quoted strings).
$ErrorActionPreference = 'Stop'
$root = 'C:\Users\libby\Default Project'
$rows = Import-Csv (Join-Path $root 'mod\work\art\grok-hq-stage\_measure.csv')
$EMD = [char]0x2014
$TIMES = [char]0x00D7

$needSecond = $rows | Where-Object {
  [int]$_.Colours -lt 40 -and
  $_.Name -match '^(UkrSU|UkrSS|UkrSA|UkrSN|ukr_sci|ukr_upg|ukr_unit|ukr_act|UkrPortrait_|UkrCB_)'
} | Sort-Object { [int]$_.Colours }, Name

$winners = $rows | Where-Object { [int]$_.Colours -ge 100 } | Sort-Object { -[int]$_.Colours } | Select-Object -First 12

$sb = New-Object System.Text.StringBuilder
[void]$sb.AppendLine('# UkraineMod - ROUND 2: the small icons came back flat')
[void]$sb.AppendLine('')
[void]$sb.AppendLine('Round 1 was excellent for large images. The **unit portraits came out beautifully** -')
[void]$sb.AppendLine('58 to 147 distinct colours each, real illustrated art. That is exactly the standard needed.')
[void]$sb.AppendLine('')
[void]$sb.AppendLine('But almost all the **60x48 icons came back as flat two-tone shapes**, only 4 to 9 distinct')
[void]$sb.AppendLine('colours. They look like empty silhouettes on a plate. These are the icons the player stares')
[void]$sb.AppendLine('at constantly in the build bar, so they are the most visible art in the game.')
[void]$sb.AppendLine('')
[void]$sb.AppendLine('## Proof the technique works (from YOUR round-1 output)')
[void]$sb.AppendLine('')
[void]$sb.AppendLine('These are files you already produced, measured in distinct colours:')
[void]$sb.AppendLine('')
foreach ($w in $winners) {
  [void]$sb.AppendLine(('- **' + $w.Name + '** : ' + $w.Colours + ' colours, ' + $w.W + 'x' + $w.H + ', ' + $w.KB + ' KB'))
}
[void]$sb.AppendLine('')
[void]$sb.AppendLine('## The problem files')
[void]$sb.AppendLine('')
[void]$sb.AppendLine('Every file below came back at under 40 colours. Redo each at the same richness as your')
[void]$sb.AppendLine('portraits above: **aim for 100+ distinct colours per icon**.')
[void]$sb.AppendLine('')

$groups = @(
  @{ Key = '^\s*'; Label = 'BUILD-BAR CAMEOS - 60x48 px'; Test = '^UkrS[USAN]'; Note = 'These are the buttons a player clicks to build things. Each must read clearly as that specific building or unit at 60x48.' },
  @{ Key = 'sci'; Label = 'SCIENCE ICONS - 60x48 px'; Test = '^ukr_sci'; Note = '' },
  @{ Key = 'upg'; Label = 'UPGRADE / UNIT ICONS - 60x48 px'; Test = '^ukr_upg|^ukr_unit|^ukr_act'; Note = '' },
  @{ Key = 'port'; Label = 'UNIT PORTRAITS - 120x96 px (these missed the round-1 upgrade)'; Test = '^UkrPortrait_'; Note = '' }
)

foreach ($g in $groups) {
  $set = $needSecond | Where-Object { $_.Name -match $g.Test }
  if (-not $set) { continue }
  [void]$sb.AppendLine('### ' + $g.Label)
  [void]$sb.AppendLine('')
  if ($g.Note -ne '') { [void]$sb.AppendLine($g.Note); [void]$sb.AppendLine('') }
  foreach ($f in $set) {
    [void]$sb.AppendLine(('- **' + $f.Name + '** : ' + $f.W + 'x' + $f.H + ', currently only ' + $f.Colours + ' colours'))
  }
  [void]$sb.AppendLine('')
}

[void]$sb.AppendLine('## HOW TO DRAW THE 60x48 ONES (the hard part)')
[void]$sb.AppendLine('')
[void]$sb.AppendLine('At 60x48 there is no room for a full scene, so the detail has to come from **rendering')
[void]$sb.AppendLine('quality**, not composition. Concretely:')
[void]$sb.AppendLine('')
[void]$sb.AppendLine('1. **Give the subject volume.** Do not fill it with one flat colour. An armoured vehicle at')
[void]$sb.AppendLine('   60x48 still needs a lit top face, a shadowed side face, and a dark underside: three')
[void]$sb.AppendLine('   distinct tones minimum, four is better. Look at how your UkrPortrait_T72 (109 colours)')
[void]$sb.AppendLine('   handles the hull; that logic scales down.')
[void]$sb.AppendLine('2. **Add a ground plane.** A thin horizon with a slightly lighter band above it, so the')
[void]$sb.AppendLine('   object sits ON something instead of floating on flat black.')
[void]$sb.AppendLine('3. **Angle the light.** One consistent direction, upper left, with highlights on the')
[void]$sb.AppendLine('   upper-left edges and shadow on the lower right. That single rule produces most of the')
[void]$sb.AppendLine('   perceived quality.')
[void]$sb.AppendLine('4. **Texture the metal.** A hint of panel lines, grime, or camo blotches. At this size that')
[void]$sb.AppendLine('   is 3-5 short strokes, not a pattern.')
[void]$sb.AppendLine('5. **Keep the Ukrainian accents.** Yellow #FFD500 and blue #0057B7 on insignia, trim, or a')
[void]$sb.AppendLine('   small flag. They are what makes it read as ours rather than generic military.')
[void]$sb.AppendLine('')
[void]$sb.AppendLine('## HARD REQUIREMENTS (unchanged from round 1)')
[void]$sb.AppendLine('')
[void]$sb.AppendLine('- **Exact pixel size per file** (60x48 or 120x96 as listed) - non-negotiable, they are')
[void]$sb.AppendLine('  pasted into a fixed sprite grid')
[void]$sb.AppendLine('- **Opaque background** - no transparency, no white margin')
[void]$sb.AppendLine('- **No text, no labels, no borders, no frames** in the image')
[void]$sb.AppendLine('- **PNG**, one file per name, filename exactly as listed')
[void]$sb.AppendLine('')
[void]$sb.AppendLine('## DELIVERABLE')
[void]$sb.AppendLine('')
[void]$sb.AppendLine('A zip of the files listed above, same filenames, same package layout as round 1.')

$out = Join-Path $root 'FOR REVIEW\GROK-BRIEF-ROUND2.md'
[System.IO.File]::WriteAllText($out, $sb.ToString(), [System.Text.UTF8Encoding]::new($false))
'wrote: ' + $out
'   size: ' + [math]::Round((Get-Item $out).Length/1KB) + ' KB'
'   files requested: ' + $needSecond.Count
'   winners cited: ' + $winners.Count
