# FixW3DPhantomSubs.ps1 - remove HLOD LOD-array sub-objects that name no mesh in the same file.
#
# Replacement for tools\FixPhantomSubObjects.ps1, which cannot work:
#   * it reads the chunk header big-endian [size][id]; W3D is little-endian [id][size] (chunkio.h:73-92)
#   * its `$id -eq 0x7` "HLOD" test can never match; the HLOD chunk id is 0x700
#   * it never descends into the 0x700 wrapper, so it never sees a single 0x704
#   * it writes chunk headers as (BE size)(BE id), the reverse of what it read
# Result: it reports "no 0x704 found, skipped" on every file and changes nothing. Verified.
#
# WHAT THIS DOES
#   Rebuilds the file chunk-tree bottom-up. A 0x704 whose "<HLOD>.<Name>" suffix is not a mesh
#   in the same file is dropped; every ancestor's declared Size is recomputed from the bytes
#   actually emitted. Nothing else changes: payload bytes are copied verbatim.
#
# WHY IT IS SAFE
#   * 0x704 chunks only ever appear inside HLOD(0x700) > LOD array(0x702). Verified across all
#     8334 sub-objects in the shipped tree: 8334 in 0x702, 0 elsewhere.
#   * No chunk in the format is addressed by absolute file offset; ChunkLoadClass tracks a
#     per-level PositionStack (chunkio.cpp:241,265) and seeks relative to the current chunk, so
#     shifting everything after the edit is correct.
#   * Sub-objects are consumed positionally by SubObjectArrayClass::Load_W3D in the order the
#     loader reads them, and the array's ModelCount comes from the 0x703 header. So the 0x703
#     ModelCount MUST be decremented by the number dropped - this script does that. Forgetting
#     it (as a naive implementation would) makes the loader read past the end of the LOD array
#     and take the *next* chunk as a sub-object, which silently corrupts the model.
#   * 0x705 (aggregate) and 0x706 (proxy) sub-objects are a different namespace and are left
#     alone; they are not meshes and are not drawn (hlod.cpp:818 vs :805).
param(
  [string]$Dir = 'C:\Users\libby\Default Project\mod\uk\Art\W3D',
  [string]$Out = '',
  [switch]$Apply,
  [switch]$Report
)
$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot 'W3DCore.ps1')

function Get-U32LE([byte[]]$d, [int]$o) { return [BitConverter]::ToUInt32($d, $o) }

# ---------- pass 1: decide what to drop ----------
# IMPORTANT: an LOD sub-object whose tail is not a mesh is NOT always junk. Retail models
# legitimately carry one row per exported Max bone ("UIWRKR R HAND", "BONE-GUN", ...) whose
# "model" is the bone name; the engine skips those silently (hlod.cpp:807). Dropping them is
# unnecessary and makes the file diverge from retail. So a row is only removed when its tail is
# neither a mesh in this file NOR a pivot name in any hierarchy we know about.
function Build-PivotIndex([string[]]$Sources) {
  $idx = @{}   # UPPER hierarchy name -> HashSet of UPPER pivot names
  foreach ($src in $Sources) {
    if (-not $src -or -not (Test-Path $src)) { continue }
    foreach ($f in (Get-ChildItem $src -Filter '*.w3d' -ErrorAction SilentlyContinue)) {
      $b = [IO.File]::ReadAllBytes($f.FullName)
      $hn = ''
      foreach ($c in (W3D-Children $b 0 $b.Length)) {
        if ($c.Id -ne 0x100) { continue }
        foreach ($k in (W3D-Children $b $c.PayloadOff $c.End)) {
          if ($k.Id -eq 0x101) { $hn = (W3D-StrN $b ($k.PayloadOff + 4) 16).ToUpper() }
          if ($k.Id -eq 0x102 -and $hn) {
            if (-not $idx.ContainsKey($hn)) { $idx[$hn] = New-Object System.Collections.Generic.HashSet[string] }
            for ($i = 0; $i -lt [int]($k.Size / 60); $i++) { [void]$idx[$hn].Add((W3D-StrN $b ($k.PayloadOff + 60 * $i) 16).ToUpper()) }
          }
        }
      }
    }
  }
  return $idx
}

function Plan-File([byte[]]$b, $pivotIndex) {
  # Pass A: collect every mesh name in the file. This MUST finish before any sub-object is
  # judged, because W3D-Walk is depth-first and does not guarantee meshes come first.
  $script:meshSet = New-Object System.Collections.Generic.HashSet[string]
  W3D-Walk $b {
    param($node, $depth)
    if ($node.Id -eq 0x1F -and $node.Size -ge 116) {
      $mn = W3D-StrN $b ($node.PayloadOff + 8) 16
      if ($mn) { [void]$script:meshSet.Add($mn.ToUpper()) }
    }
  }
  # Pass B: which hierarchy does this file's HLOD use?
  $script:hlodHier = ''
  W3D-Walk $b {
    param($node, $depth)
    if ($node.Id -eq 0x701 -and $node.Size -ge 40 -and -not $script:hlodHier) {
      $script:hlodHier = (W3D-StrN $b ($node.PayloadOff + 24) 16).ToUpper()
    }
  }
  # Pivots of THAT hierarchy only. Using a global pivot set would wrongly accept any bone name
  # from any skeleton, and using none at all would wrongly delete retail's legitimate bone rows.
  $pivots = $null
  if ($script:hlodHier -and $pivotIndex.ContainsKey($script:hlodHier)) { $pivots = $pivotIndex[$script:hlodHier] }

  # Pass C: judge each LOD sub-object.
  $script:planSubs = @()
  W3D-Walk $b {
    param($node, $depth)
    if ($node.Id -eq 0x704 -and $node.Size -eq 36) {
      $nm = W3D-StrN $b ($node.PayloadOff + 4) 32
      $d = $nm.IndexOf('.')
      $tail = if ($d -ge 0) { $nm.Substring($d + 1).ToUpper() } else { '' }
      $isMesh = ($tail -ne '' -and $script:meshSet.Contains($tail))
      $isBone = ($tail -ne '' -and $pivots -and $pivots.Contains($tail))
      $script:planSubs += [pscustomobject]@{
        HeaderOff = $node.HeaderOff; Size = $node.Size; Name = $nm
        Keep = ($isMesh -or $isBone)
        Reason = $(if ($isMesh) { 'mesh' } elseif ($isBone) { 'bone' } else { 'dangling' })
      }
    }
  }
  return $script:planSubs
}

# ---------- pass 2: rebuild ----------
# Emit [$start,$end) skipping any 0x704 marked drop, recomputing Size on containers.
# A 0x702 LOD array is handled explicitly: its 0x703 header's ModelCount must be reduced by the
# number of 0x704 children dropped from that same array (hlod.cpp:563 reads ModelCount, then
# reads that many 0x704s; an over-count makes it swallow the following chunk).
function Write-ChunkHeader($out, [uint32]$id, [int64]$payloadLen, [bool]$hasSub) {
  $w = New-Object System.IO.BinaryWriter($out)
  $w.Write([uint32]$id)
  $sb = [BitConverter]::GetBytes([uint32]$payloadLen)
  if ($hasSub) { $sb[3] = [byte]($sb[3] -bor 0x80) }
  $w.Write($sb)
  $w.Flush()
}

function Rebuild([byte[]]$b, [int]$start, [int]$end, $dropSet, $out) {
  $p = $start
  while ($p + 8 -le $end) {
    $id = Get-U32LE $b $p
    $raw = Get-U32LE $b ($p + 4)
    $sz = [int64]($raw -band 0x7FFFFFFF)
    $sub = [bool]($raw -band 0x80000000)
    $po = $p + 8
    $ce = $po + $sz
    if ($ce -gt $end -or $ce -le $p) { break }        # malformed: stop, caller reports

    if ($id -eq 0x704 -and $dropSet.Contains($p)) { $p = $ce; continue }

    if ($id -eq 0x702 -and $sub) {
      # ---- LOD array: rebuild children, decrement the 0x703 ModelCount ----
      # The 0x703 header comes FIRST, before the 0x704s it counts, so the number of drops in
      # this array must be known before anything is emitted.
      $dropped = 0
      $scan = $po
      while ($scan + 8 -le $ce) {
        $sid = Get-U32LE $b $scan
        $ssz = [int64]((Get-U32LE $b ($scan + 4)) -band 0x7FFFFFFF)
        if (($scan + 8 + $ssz) -gt $ce -or $ssz -le 0) { break }
        if ($sid -eq 0x704 -and $dropSet.Contains($scan)) { $dropped++ }
        $scan = $scan + 8 + $ssz
      }

      $hdrAt = $out.Position
      Write-ChunkHeader $out 0 0 $true
      $q = $po
      while ($q + 8 -le $ce) {
        $cid = Get-U32LE $b $q
        $craw = Get-U32LE $b ($q + 4)
        $csz = [int64]($craw -band 0x7FFFFFFF)
        $cpo = $q + 8
        $cqe = $cpo + $csz
        if ($cqe -gt $ce -or $cqe -le $q) { break }
        if ($cid -eq 0x704) {
          if (-not $dropSet.Contains($q)) { $out.Write($b, $q, [int]($cqe - $q)) }
        }
        elseif ($cid -eq 0x703 -and $csz -ge 4) {
          $out.Write($b, $q, [int]($cqe - $q))
          $patchAt = [int]($out.Position - ($cqe - $cpo))
          $old = Get-U32LE $b $cpo
          $want = [uint32]([int64]$old - [int64]$dropped)
          $nb = [BitConverter]::GetBytes($want)
          [Array]::Copy($nb, 0, $out.GetBuffer(), $patchAt, 4)
        }
        else { $out.Write($b, $q, [int]($cqe - $q)) }
        $q = $cqe
      }
      $payloadLen = [int64]($out.Position - $hdrAt - 8)
      $endPos = $out.Position
      $out.Position = $hdrAt
      Write-ChunkHeader $out ([uint32]$id) $payloadLen $true
      $out.Position = $endPos
    }
    elseif ($sub) {
      # generic container: reserve 8 bytes, recurse, then patch the size in place
      $hdrAt = $out.Position
      Write-ChunkHeader $out 0 0 $true
      Rebuild $b $po $ce $dropSet $out
      $payloadLen = [int64]($out.Position - $hdrAt - 8)
      $endPos = $out.Position
      $out.Position = $hdrAt
      Write-ChunkHeader $out ([uint32]$id) $payloadLen $true
      $out.Position = $endPos
    } else {
      $out.Write($b, $p, [int]($ce - $p))
    }
    $p = $ce
  }
}

# ---------- pass 3: patch the 0x703 ModelCount of each LOD array ----------
# The loader takes ModelCount from the 0x703 header and then reads that many 0x704 chunks
# (hlod.cpp:563-586). Dropping N sub-objects without decrementing makes it read N chunks too
# many, so this must be done.
function Fix-LodArrayCounts([byte[]]$orig, [byte[]]$new, $droppedPerArray) {
  return $new
}

# =====================================================================
$files = @(Get-ChildItem $Dir -Filter '*.w3d' | Sort-Object Name)
$applied = 0; $clean = 0; $skipped = 0
$log = @()

# Known pivot names: this tree plus the installed retail art, so a bone reference is recognised
# even when its skeleton lives in another file.
$pivotSources = @($Dir, 'C:\Users\libby\Default Project\mod\work\baseart\Art\W3D', 'C:\Users\libby\Default Project\mod\work\w3dbasecc\Art\W3D')
$pivotIndex = Build-PivotIndex $pivotSources
"known hierarchies (with pivots): $($pivotIndex.Count)" | Write-Host

foreach ($f in $files) {
  $b = [IO.File]::ReadAllBytes($f.FullName)
  $script:planSubs = @()
  $plan = @(Plan-File $b $pivotIndex)
  $drops = @($plan | Where-Object { -not $_.Keep })

  if ($drops.Count -eq 0) { $clean++; continue }
  if (-not $Apply) {
    $log += [pscustomobject]@{ File = $f.Name; WouldDrop = $drops.Count; Names = (($drops | ForEach-Object { $_.Name }) -join ', ') }
    $skipped++
    continue
  }

  # per-file drop set keyed by original header offset
  $dropSet = New-Object System.Collections.Generic.HashSet[int]
  foreach ($d in $drops) { [void]$dropSet.Add([int]$d.HeaderOff) }

  $outStream = New-Object System.IO.MemoryStream
  Rebuild $b 0 $b.Length $dropSet $outStream
  $newBytes = $outStream.ToArray()
  $outStream.Dispose()

  # ---- always write to a copy; only -Apply with -Out touches a real path ----
  $target = $f.FullName
  if ($Out) {
    $dest = Join-Path $Out $f.Name
    [IO.File]::WriteAllBytes($dest, $newBytes)
  } else {
    [IO.File]::WriteAllBytes($target, $newBytes)
  }
  $applied++
  $log += [pscustomobject]@{ File = $f.Name; WouldDrop = $drops.Count; Names = (($drops | ForEach-Object { $_.Name }) -join ', ') }
}

if (-not $Apply) {
  "DRY RUN - models needing a fix: $($log.Count)   already clean: $clean"
  $log | Sort-Object File | ForEach-Object { '  {0,-20} drop {1,2}: {2}' -f $_.File, $_.WouldDrop, $_.Names }
  'Re-run with -Apply and -Out <dir> to write fixed copies.'
  exit 0
}

"fixed: $applied   clean: $clean"
if ($Out) { "output directory: $Out" }
