# CCXModels.ps1 - Track A models: build UKRCCX{,_D,_E,_N,_DN,_EN}.w3d from the shipped UKRCMDHQ* files.
#
# Nothing shipped is touched: sources are read, outputs are new files under mod\uk\Art\W3D.
# Per state:
#   1. rename model identity   UKRCMDHQ{_S} -> UKRCCX{_S}  (hierarchy, anim header, HLOD, containers)
#   2. retag every mesh        C<n>XXXX -> X<n>XXXX          (keeps the per-file mesh-name rule)
#   3. re-dot every sub-object  "<OLD>.X<n>XXXX" -> "<NEW>.X<n>XXXX"
#   4. remap the texture names  UKR_* -> the ukr_ccx_* identity set (W3DRebuild, resizes chunks)
#
# The X tag (not C) is deliberate: mesh prototype names are global and first-wins, and the modal has
# verified 0 collisions must hold across the WHOLE UKR ship dir, so UKRCCX must not reuse C1..C6.
param(
  [string]$SrcDir = 'C:\Users\libby\Default Project\mod\uk\Art\W3D',
  [string]$OutDir = 'C:\Users\libby\Default Project\mod\uk\Art\W3D',
  [string]$WorkDir = 'C:\Users\libby\Default Project\mod\work\ccx',
  [string]$Tools = 'C:\Users\libby\Default Project\tools'
)
$ErrorActionPreference = 'Stop'
New-Item -ItemType Directory -Force $WorkDir | Out-Null

$states = @(
  @{ Suffix = ''; Tag = 'X1'; SrcTag = 'C1' },
  @{ Suffix = '_D'; Tag = 'X2'; SrcTag = 'C2' },
  @{ Suffix = '_E'; Tag = 'X3'; SrcTag = 'C4' },
  @{ Suffix = '_N'; Tag = 'X4'; SrcTag = 'C6' },
  @{ Suffix = '_DN'; Tag = 'X5'; SrcTag = 'C3' },
  @{ Suffix = '_EN'; Tag = 'X6'; SrcTag = 'C5' }
)

function U32([byte[]]$d, [int]$o) { return ([int]$d[$o]) -bor ([int]$d[$o+1] -shl 8) -bor ([int]$d[$o+2] -shl 16) -bor ([int]$d[$o+3] -shl 24) }
function StrA([byte[]]$d, [int]$o, [int]$n) { $e = $o; while ($e -lt ($o + $n) -and $d[$e] -ne 0) { $e++ }; [System.Text.Encoding]::ASCII.GetString($d, $o, $e - $o) }

foreach ($st in $states) {
  $src = Join-Path $SrcDir ("UkrCmdHQ" + $st.Suffix + ".w3d")
  if (-not (Test-Path $src)) { throw "missing source $src" }
  $b = [System.IO.File]::ReadAllBytes($src)

  # collect mesh names (0x1F) so we can build the mesh map
  $meshNames = New-Object System.Collections.Generic.List[string]
  $script:tmp = $meshNames
  $pos = 0
  while ($pos + 8 -le $b.Length) {
    $cid = U32 $b $pos; $raw = U32 $b ($pos + 4); $size = $raw -band 0x7FFFFFFF
    $data = $pos + 8; $cend = $data + $size
    if ($cend -gt $b.Length) { break }
    if ($cid -eq 0 -and ($raw -band 0x80000000)) {
      $q = $data
      while ($q + 8 -le $cend) {
        $c2 = U32 $b $q; $r2 = U32 $b ($q + 4); $s2 = $r2 -band 0x7FFFFFFF
        if ($c2 -eq 0x1F -and $s2 -ge 108) { $meshNames.Add((StrA $b ($q + 16) 16)) }
        $q = $q + 8 + $s2
      }
    }
    $pos = $cend
  }
  if ($meshNames.Count -eq 0) { throw "no meshes found in $src" }

  # build the mesh map: our source tag -> our output tag
  $mapFile = Join-Path $WorkDir ("ccx-mesh" + $st.Suffix + ".tsv")
  $lines = New-Object System.Collections.Generic.List[string]
  $srcTagU = $st.SrcTag
  $outTag = $st.Tag
  $bad = 0
  foreach ($mn in $meshNames) {
    if ((-not $mn.ToUpper().StartsWith($srcTagU)) -or $mn.Length -le 2) { $bad++; continue }
    $newName = $outTag + $mn.Substring(2)
    if ($newName.Length -gt 15) { throw "mesh name too long: $newName" }
    $lines.Add(($mn + [char]9 + $newName))
  }
  if ($bad -gt 0) { throw "$bad mesh names in $src do not start with $srcTagU" }
  [System.IO.File]::WriteAllLines($mapFile, $lines, (New-Object System.Text.UTF8Encoding($false)))

  $oldModel = 'UKRCMDHQ' + $st.Suffix
  $newModel = 'UKRCCX' + $st.Suffix
  $stage1 = Join-Path $WorkDir ("s1" + $st.Suffix + ".w3d")
  $stage2 = Join-Path $WorkDir ("s2" + $st.Suffix + ".w3d")

  # ---- step 1: identity rename + mesh retag + sub re-dot, in ONE pass.
  # W3DPatch rewrites 0x704 subs only via the mesh map, keeping the old prefix, so do the identity rename
  # first and then fix the sub prefix with a targeted rewrite (PrefixSubs only dots bare names).
  & powershell -NoProfile -ExecutionPolicy Bypass -File (Join-Path $Tools 'W3DPatch.ps1') `
    -Src $src -Dst $stage1 -OldModel $oldModel -NewModel $newModel -MeshMapFile $mapFile | ForEach-Object { "  $_" }

  # ---- step 2: rewrite the sub-object prefix old->new (0x704 name field, 32 bytes)
  $b1 = [System.IO.File]::ReadAllBytes($stage1)
  $fix = 0
  $pos = 0
  while ($pos + 8 -le $b1.Length) {
    $cid = U32 $b1 $pos; $raw = U32 $b1 ($pos + 4); $size = $raw -band 0x7FFFFFFF
    $data = $pos + 8; $cend = $data + $size
    if ($cend -gt $b1.Length) { break }
    if ($cid -eq 0x704 -and $size -ge 36) {
      $cur = StrA $b1 ($data + 4) 32
      $dot = $cur.IndexOf('.')
      if ($dot -lt 0) { throw "sub-object not dotted after patch: $cur" }
      $rest = $cur.Substring($dot + 1)
      $newSub = $newModel + '.' + $rest
      if ($newSub.Length -gt 31) { throw "sub name too long: $newSub" }
      for ($k = 0; $k -lt 32; $k++) { $b1[$data + 4 + $k] = 0 }
      $nb = [System.Text.Encoding]::ASCII.GetBytes($newSub)
      [Array]::Copy($nb, 0, $b1, $data + 4, $nb.Length)
      $fix++
    }
    $pos = $cend
  }
  [System.IO.File]::WriteAllBytes($stage1, $b1)

  # ---- step 3: texture remap. Same old->new mapping for every state; failure fast if a name is unknown.
  & powershell -NoProfile -ExecutionPolicy Bypass -File (Join-Path $Tools 'W3DRebuild.ps1') `
    -Src $stage1 -Dst $stage2 -MapFile (Join-Path $WorkDir 'ccx-tex.tsv') | ForEach-Object { "  $_" }

  $final = Join-Path $OutDir ($newModel + '.w3d')
  Copy-Item $stage2 $final -Force
  "built {0,-14} from {1,-14} tag {2}  meshes={3}  subs reprefixed={4}  -> {5} bytes" -f `
    ($newModel + '.w3d'), ("UkrCmdHQ" + $st.Suffix + ".w3d"), $outTag, $meshNames.Count, $fix, (Get-Item $final).Length
}
''
'done.'
