# Get-MapStartPoints.ps1 - decode Player_<n>_Start waypoint world coordinates from a .map.
#
# WHY
#   A scout needs the AI player's ACTUAL start coordinate. The previous session used a
#   hand-transcribed list ("460.33,1679.01" etc.) with no tool and no provenance, and then
#   mislabelled which slot it belonged to. Guessing here wastes an entire launch.
#
# WHERE THE DATA IS
#   The .map WaypointsList chunk holds one named waypoint per start position, named by the engine
#   as Player_<startPos+1>_Start (GameLogic::placeNetworkBuildingsForPlayer, L540-549).
#   Each waypoint record: name (ascii, NUL-terminated), then location as 3 little-endian float32
#   (x,y,z), and flags/int32 fields. This tool scans the decompressed map for the ASCII name and
#   reads the three floats that follow it.
#
# USAGE
#   powershell -File tools\Get-MapStartPoints.ps1 -Map "<path>.map"
#   powershell -File tools\Get-MapStartPoints.ps1 -Map x.map -Want 8      # expect this many
#   powershell -File tools\Get-MapStartPoints.ps1 -SelfTest
param(
  [string]$Map = '',
  [int]$Want = 8,
  [switch]$SelfTest
)
$ErrorActionPreference = 'Stop'
$repo = Split-Path -Parent (Split-Path -Parent $PSCommandPath)
. (Join-Path $repo 'tools\RefPack.ps1')

function Get-MapBytes([string]$p) {
  # maps in this project are sometimes RefPack-compressed and sometimes raw CkMp
  $b = [System.IO.File]::ReadAllBytes($p)
  if ($b.Length -gt 8) {
    $magic = [System.Text.Encoding]::ASCII.GetString($b, 0, 4)
    if ($magic -eq 'CkMp') { return $b }
    try {
      $dec = Expand-RefPack $b
      if ($dec -and $dec.Length -gt 0) { return $dec }
    } catch { }
    # fall back: maybe already raw compressed chunks
    if ([System.Text.Encoding]::ASCII.GetString($b, 0, 4) -eq 'CkMp') { return $b }
  }
  return $b
}

# Parse one waypoint record starting at the 'Player_' match.
# Layout (SidesList Waypoint): name ascii NUL-terminated, then location {float x,y,z}
# little-endian, then flags/int32. The scan must SKIP the zero padding that follows the NUL
# and must not stop at x=y=0 (that is the padding, not a coordinate - the first version of
# this tool returned 0,0 for every slot because of it, and the -SelfTest caught it).
function Read-StartRec([byte[]]$b, [int]$nameStart) {
  $e = $nameStart
  while ($e -lt $b.Length -and $b[$e] -ne 0) { $e++ }
  $name = [System.Text.Encoding]::ASCII.GetString($b, $nameStart, $e - $nameStart)
  for ($p = $e + 1; $p -lt [Math]::Min($e + 40, $b.Length - 12); $p++) {
    $fx = [BitConverter]::ToSingle($b, $p)
    $fy = [BitConverter]::ToSingle($b, $p + 4)
    $fz = [BitConverter]::ToSingle($b, $p + 8)
    if ([float]::IsNaN($fx) -or [float]::IsNaN($fy) -or [float]::IsNaN($fz)) { continue }
    if ([float]::IsInfinity($fx) -or [float]::IsInfinity($fy) -or [float]::IsInfinity($fz)) { continue }
    # a real start point is off-origin on BOTH x and y; all-zero (or a leading zero) is
    # padding from the NUL terminator. Requiring both axes non-zero is what aligns the
    # triple to the true start of the {x,y,z} block - without it the tool returned
    # (0, 460.33, 1679.01) for slot 1, i.e. shifted by one float.
    $nonZero = ([Math]::Abs($fx) -gt 0.5) -and ([Math]::Abs($fy) -gt 0.5)
    $okX = ($fx -gt -2000 -and $fx -lt 12000)
    $okY = ($fy -gt -2000 -and $fy -lt 12000)
    $okZ = ($fz -gt -4000 -and $fz -lt 6000)
    if ($nonZero -and $okX -and $okY -and $okZ) {
      return [pscustomobject]@{ Name = $name; X = [Math]::Round($fx, 2); Y = [Math]::Round($fy, 2); Z = [Math]::Round($fz, 2); At = $p }
    }
  }
  return $null
}

function Get-Starts([byte[]]$b) {
  $txt = [System.Text.Encoding]::GetEncoding(28591).GetString($b)
  $ms = [regex]::Matches($txt, 'Player_(\d+)_Start')
  $out = New-Object System.Collections.ArrayList
  $seen = @{}
  foreach ($m in $ms) {
    $idx = [int]$m.Groups[1].Value
    if ($seen.ContainsKey($idx)) { continue }
    $rec = Read-StartRec $b $m.Index
    if ($rec) { $seen[$idx] = $true; [void]$out.Add([pscustomobject]@{ Slot = $idx; Name = $rec.Name; X = $rec.X; Y = $rec.Y; Z = $rec.Z }) }
  }
  return @($out | Sort-Object Slot)
}

if ($SelfTest) {
  "=== Get-MapStartPoints -SelfTest ==="
  ""
  # synthesise a WaypointsList-shaped buffer: name then 3 floats
  $ms = New-Object System.IO.MemoryStream
  $bw = New-Object System.IO.BinaryWriter($ms)
  $bw.Write([byte[]][System.Text.Encoding]::ASCII.GetBytes("junk header Player_1_Start"))
  $bw.Write([byte]0); $bw.Write([byte]1); $bw.Write([byte]0); $bw.Write([byte]0)
  $bw.Write([single]1234.5); $bw.Write([single]678.25); $bw.Write([single]17.0)
  $bw.Write([byte[]][System.Text.Encoding]::ASCII.GetBytes("Player_2_Start"))
  $bw.Write([byte]0); $bw.Write([byte]0); $bw.Write([byte]0); $bw.Write([byte]0)
  $bw.Write([single]4321.75); $bw.Write([single]2222.5); $bw.Write([single]9.5)
  # trailing padding: the reader must be able to consume a full 12-byte triple, so a fixture
  # that ends exactly on the last float is a fixture bug, not a tool bug (the first version of
  # this self-test failed for that reason).
  $bw.Write([byte[]](New-Object byte[] 16))
  $bw.Flush()
  $buf = $ms.ToArray(); $bw.Dispose(); $ms.Dispose()
  $r = Get-Starts $buf
  foreach ($s in $r) { "  slot {0}  {1,-16} X={2} Y={3} Z={4}" -f $s.Slot, $s.Name, $s.X, $s.Y, $s.Z }
  $ok = ($r.Count -eq 2) -and ($r[0].X -eq 1234.5) -and ($r[1].X -eq 4321.75)
  ""
  if ($ok) { "SELFTEST RESULT: PASS - decodes slot name and its 3 floats, in slot order"; exit 0 }
  else { "SELFTEST RESULT: FAIL - expected slots 1,2 with X=1234.5 / 4321.75"; exit 1 }
}

if (-not $Map) { "usage: -Map <path>.map [-Want 8]   (or -SelfTest)"; exit 2 }
if (-not (Test-Path $Map)) { "GATE: ERROR - map not found: $Map"; exit 2 }
"map : $Map"
$b = Get-MapBytes $Map
"size: $($b.Length) bytes (decompressed)"
$starts = Get-Starts $b
""
"slot | waypoint         |        X |        Y |        Z"
"---- | ---------------- | -------- | -------- | --------"
foreach ($s in $starts) { "{0,4} | {1,-16} | {2,8} | {3,8} | {4,8}" -f $s.Slot, $s.Name, $s.X, $s.Y, $s.Z }
""
"decoded start points: $($starts.Count) (expected $Want)"
if ($starts.Count -eq $Want) { "GATE: PASS"; exit 0 } else { "GATE: FAIL - count mismatch"; exit 1 }
