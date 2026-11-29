# AD9-flat+dup.ps1 - (a) flag near-flat / degenerate stencil cells, (b) audit the 60x48
# BUTTON cameo sheet for the same duplicate-cell defect. Numbers only.
$ErrorActionPreference = 'Stop'
$root = 'C:\Users\libby\Default Project'
$tex  = Join-Path $root 'mod\uk\Art\Textures'

function ReadTgaTop([string]$p) {
  $b = [System.IO.File]::ReadAllBytes($p)
  $w  = [int]$b[12] -bor ([int]$b[13] -shl 8)
  $h  = [int]$b[14] -bor ([int]$b[15] -shl 8)
  $div = [int]([int]$b[16] / 8)
  $top = [bool](([int]$b[17]) -band 0x20)
  $off = 18 + [int]$b[0]
  $rgb = New-Object byte[] ($w * $h * 3)
  for ($y = 0; $y -lt $h; $y++) {
    $sy = if ($top) { $y } else { $h - 1 - $y }
    $srow = $off + $sy * $w * $div
    for ($x = 0; $x -lt $w; $x++) {
      $i = $srow + $x * $div; $d = ($y * $w + $x) * 3
      $rgb[$d]=$b[$i+2]; $rgb[$d+1]=$b[$i+1]; $rgb[$d+2]=$b[$i]
    }
  }
  return [pscustomobject]@{ W=$w; H=$h; RGB=$rgb }
}

function FlatStats($img,$x0,$y0,$cw,$ch) {
  $set = New-Object 'System.Collections.Generic.HashSet[int]'
  $sumL=0.0;$n=0.0;$sumL2=0.0
  $edge=0.0
  for($y=$y0;$y -lt ($y0+$ch);$y++){for($x=$x0;$x -lt ($x0+$cw);$x++){
    $i=($y*$img.W+$x)*3
    $r=[int]$img.RGB[$i];$g=[int]$img.RGB[$i+1];$b=[int]$img.RGB[$i+2]
    [void]$set.Add(($r -shl 16) -bor ($g -shl 8) -bor $b)
    $L=0.2126*$r+0.7152*$g+0.0722*$b; $sumL+=$L; $sumL2+=($L*$L); $n++
    if ($x+1 -lt ($x0+$cw)) {
      $j=$i+3
      $L2=0.2126*[int]$img.RGB[$j]+0.7152*[int]$img.RGB[$j+1]+0.0722*[int]$img.RGB[$j+2]
      $edge += [Math]::Abs($L-$L2)
      $n++
    }
  }}
  $meanL=$sumL/$n
  $var=([Math]::Max(0.0,($sumL2/$n)-($meanL*$meanL)))
  return [pscustomobject]@{
    Colours=$set.Count
    MeanL=[Math]::Round($meanL,1)
    SD=[Math]::Round([Math]::Sqrt($var),1)
    Edge=[Math]::Round($edge/$n,1)
  }
}

$sheet = ReadTgaTop (Join-Path $tex 'ukr_ui_portraits.tga')
$cells = @(
 @(1,1,'CmdCenter-empty?'), @(125,1,'Saper'), @(249,1,'Strilets'), @(373,1,'Hranatometnyk'),
 @(497,1,'Pidryvnyk'), @(621,1,'Diversant'), @(745,1,'TrophyTeam'), @(869,1,'Volunteer'),
 @(1,101,'Mobilisation'), @(125,101,'Sokol'), @(249,101,'Vesna'), @(373,101,'IglaPost'),
 @(497,101,'Himars'), @(621,101,'Barracks'), @(745,101,'ArmourPlant'), @(869,101,'AidDepot'),
 @(1,201,'VolunteerCentre'), @(249,201,'Pidpillia'), @(373,201,'ControlledMine'), @(497,201,'Airfield'),
 @(621,201,'Patriot'), @(125,301,'Pickup'), @(249,301,'Shilka'), @(373,301,'DemolitionTruck'),
 @(497,301,'HimarsMobile'), @(869,301,'MiG'), @(1,401,'FPV'), @(125,401,'Bober'),
 @(249,401,'ReconDrone'), @(373,401,'Liutyi'), @(497,401,'RebuildSite')
)

Write-Output '=== STENCIL SHEET CELL DEGENERACY (flagged: SD<6 or Colours<120) ==='
$res=@()
foreach($c in $cells){
  $s = FlatStats $sheet $c[0] $c[1] 120 96
  $flag = ''
  if ($s.Colours -lt 120) { $flag += 'FLAT ' }
  if ($s.SD -lt 6) { $flag += 'LOW-VARIANCE ' }
  $res += [pscustomobject]@{Subject=$c[2];Cell="$($c[0]),$($c[1])";Colours=$s.Colours;SD=$s.SD;Edge=$s.Edge;MeanL=$s.MeanL;Flag=$flag}
}
$res | Format-Table -AutoSize | Out-String -Width 200 | Write-Output

Write-Output ''
Write-Output '=== BUTTON CAMEO SHEET ukr_ui_cameos.tga ==='
$cp = Join-Path $tex 'ukr_ui_cameos.tga'
$cameo = ReadTgaTop $cp
Write-Output "  $($cameo.W)x$($cameo.H)  bytes=$((Get-Item $cp).Length)"

# cameo cells are 60x48; find the pitch by probing
$ini = Join-Path $root 'mod\uk\Data\INI\MappedImages\HandCreated\UkraineMappedImages.INI'
$c2 = Get-Content $ini
$rows=@();$cur='';$t=''
foreach($l in $c2){
  if($l -match '^\s*MappedImage\s+(\S+)'){ $cur=$Matches[1] }
  elseif($l -match '^\s*Texture\s*=\s*(\S+)'){ $t=$Matches[1] }
  elseif($l -match '^\s*Coords\s*=\s*Left:(\d+)\s+Top:(\d+)\s+Right:(\d+)\s+Bottom:(\d+)'){
    $rows += [pscustomobject]@{Image=$cur;Texture=$t;L=[int]$Matches[1];T=[int]$Matches[2];R=[int]$Matches[3];B=[int]$Matches[4]}
  }
}
$cameoRows = $rows | Where-Object { $_.Texture -eq 'ukr_ui_cameos.tga' }
Write-Output "  cameo MappedImages wired: $($cameoRows.Count)"

Write-Output ''
Write-Output '=== CAMEO DUPLICATE CELLS (byte-exact, 60x48) ==='
$byContent = @{}
foreach ($r in $cameoRows) {
  $cw = $r.R-$r.L; $ch = $r.B-$r.T
  $sb = New-Object System.Text.StringBuilder
  for($y=$r.T;$y -lt $r.B;$y++){ for($x=$r.L;$x -lt $r.R;$x++){
    $i=($y*$cameo.W+$x)*3
    [void]$sb.Append([char]$cameo.RGB[$i])
    [void]$sb.Append([char]$cameo.RGB[$i+1])
    [void]$sb.Append([char]$cameo.RGB[$i+2]) }}
  $key = "$cw x $ch :: " + $sb.ToString().GetHashCode()
  if (-not $byContent.ContainsKey($key)) { $byContent[$key] = @() }
  $byContent[$key] += $r.Image
}
$dupGroups = $byContent.GetEnumerator() | Where-Object { $_.Value.Count -gt 1 }
if ($dupGroups) {
  foreach($g in $dupGroups){ Write-Output ("  {0} identical: {1}" -f $g.Value.Count, ($g.Value -join ' == ')) }
} else { Write-Output '  none' }
Write-Output ("  total cameo identities: {0}; distinct contents: {1}" -f $cameoRows.Count, $byContent.Count)
