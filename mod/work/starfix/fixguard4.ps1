$ErrorActionPreference = 'Stop'
$path = 'C:\Users\libby\Default Project\tools\CheckForbiddenSymbols.ps1'
$txt  = [System.IO.File]::ReadAllText($path)

# Insert an insignia classifier just before the self-test section, and use it in CheckOne.
$marker = '# ------------------------------------------------------------------ self test'
if ($txt.IndexOf($marker) -lt 0) { throw 'self-test marker missing' }

$insert = @'
# ------------------------------------------------------------------ context
# A five-pointed star is NOT automatically a Soviet emblem. It is also the US
# and Ukrainian rank pip (БЗСв: junior officers wear one to four stars on the
# shoulder boards), and it appears on campaign medals. DESIGN-LAW L3 forbids a
# Soviet star as the FACTION'S NATIONAL MARK - not rank insignia.
#
# What separates them, and how this guard tells them apart without judgement:
#   * a rank pip is SMALL and appears in GROUPS (2, 3, 4 identical cogs side by
#     side, or stacked on a shield);
#   * a national emblem is ONE large device, often inside a roundel or wreath.
# Both are facts measured from the component set, not art opinions.
#
# $ExemptInsignia   - only looks at components that are NOT ranked as pips
# $InsigniaMinCount - how many similar cogs on one sheet count as "insignia"
function ClassifyComponents($stats, $W, $H) {
  # cluster by (rounded width, rounded height, rounded area) at 15% tolerance
  $list = @()
  foreach ($id in $stats.Keys) {
    $st = $stats[$id]
    if ($st.Px -lt 120) { continue }
    $rw = $st.X1 - $st.X0 + 1; $rh = $st.Y1 - $st.Y0 + 1
    if ($rw -lt 12 -or $rh -lt 12) { continue }
    $fill = $st.Px / [double]($rw * $rh)
    if ($fill -lt 0.30) { continue }
    $list += [PSCustomObject]@{ Id=$id; W=$rw; H=$rh; Px=$st.Px }
  }
  # a "pip group" = >=3 components whose w,h and area agree within 15%
  $isPip = @{}
  for ($i = 0; $i -lt $list.Count; $i++) {
    $groupN = 0
    for ($j = 0; $j -lt $list.Count; $j++) {
      if ($i -eq $j) { continue }
      $a = $list[$i]; $b = $list[$j]
      $dw = [Math]::Abs($a.W - $b.W) / [double][Math]::Max(1,$a.W)
      $dh = [Math]::Abs($a.H - $b.H) / [double][Math]::Max(1,$a.H)
      $dp = [Math]::Abs($a.Px - $b.Px) / [double][Math]::Max(1,$a.Px)
      if ($dw -le 0.15 -and $dh -le 0.15 -and $dp -le 0.20) { $groupN++ }
    }
    if ($groupN -ge ($InsigniaMinCount - 1)) { $isPip[$list[$i].Id] = $true }
  }
  return $isPip
}

'@

$txt = $txt.Substring(0, $txt.IndexOf($marker)) + $insert + $txt.Substring($txt.IndexOf($marker))

# use it in CheckOne
$oldCheck = @'
function CheckOne([string]$file) {
  $img = ReadTga $file
  $lr = LabelGold $img
  $hits = @()
  foreach ($id in $lr.Stats.Keys) {
'@
$newCheck = @'
function CheckOne([string]$file) {
  $img = ReadTga $file
  $lr = LabelGold $img
  $pipIds = @{}
  if ($ExemptInsignia) { $pipIds = ClassifyComponents $lr.Stats $img.W $img.H }
  $hits = @()
  foreach ($id in $lr.Stats.Keys) {
    if ($ExemptInsignia -and $pipIds.ContainsKey($id)) { continue }
'@
if ($txt.IndexOf($oldCheck) -lt 0) { throw 'CheckOne marker missing' }
$txt = $txt.Replace($oldCheck, $newCheck)

# params
$txt = $txt.Replace("  [double]`$C144Min = 0.80,", "  [double]`$C144Min = 0.80,`r`n  [switch]`$ExemptInsignia = `$true,`r`n  [int]`$InsigniaMinCount = 3,")

# header note
$txt = $txt.Replace(
 'Write-Output ("  rule: gold component with exactly {0} radial peaks and max/min radius >= {1}" -f $PeakCount,$RatioMin)',
 'Write-Output ("  rule: gold component with 5-fold radial periodicity, max/min radius >= {0}; rank-pip groups exempt: {1}" -f $RatioMin,$ExemptInsignia)')

[System.IO.File]::WriteAllText($path, $txt, (New-Object System.Text.UTF8Encoding($false)))
Write-Output 'guard: insignia classifier added'
