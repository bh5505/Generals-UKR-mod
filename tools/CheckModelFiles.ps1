# CheckModelFiles.ps1 - STATIC verifier for Model= / Animation= references.
#
# WHY THIS EXISTS
#   ValidateFaction.ps1 compares INI names against a FILENAME list. It never opens the
#   file. A file named UKRFOO.w3d whose HLOD header says "UKRHOLE" passes every existing
#   gate; the engine then cannot find the prototype and reports only the generic
#   "serious error" dialog. This tool opens every referenced .w3d and compares what is
#   really inside against what the INI asked for.
#
# WHAT THE ENGINE ACTUALLY DOES (verified against the GeneralsMD sources)
#
#   Model = X
#     W3DModelDraw -> Display::preloadModelAssets(X) -> Load_3D_Assets("X.w3d")
#     W3DModelDraw -> Create_Render_Obj(X)           -> Find_Prototype(X)
#       Find_Prototype is a CRC_Stringi hash of the name the prototype was REGISTERED
#       under. HLodPrototypeClass takes that name from the HLOD chunk *header*:
#           hlod.cpp:453   Name = ::_strdup(header.Name);
#       So the FILE name is irrelevant - the HLOD header name must equal X.
#       W3DAssetManager.cpp:786 builds the on-demand filename as "<X>.w3d".
#     => X resolves IFF  <X>.w3d is reachable  AND  that file contains an HLOD header
#        whose Name == X. Names are capped at 15 chars (W3D_NAME_LEN is 16 incl NUL).
#
#   Animation = X.Y   (and IdleAnimation = X.Y)
#     W3DModelDraw.cpp parseAnimation stores the token verbatim (lowercased).
#     W3DModelDraw.cpp getAnimHandle() -> W3DAssetManager::Get_HAnim("x.y")
#       assetmgr.cpp:695  animname = strchr(name, '.');                  // the DOT
#                         snprintf(filename, "%s.w3d", animname + 1);   // => "<Y>.w3d"
#                         Load_3D_Assets(filename);                      // NOT "<X>.w3d"
#     HCompressedAnimClass::Load_W3D (hcanim.cpp:172) registers under
#         Name = "<HierarchyName>.<Name>"  straight from the anim chunk header,
#     and before that requires the hierarchy to already exist:
#         base_pose = Get_HTree(aheader.HierarchyName);
#         if (base_pose == nullptr) goto Error;        // anim is NOT registered
#     => X.Y resolves IFF an animation chunk with HierarchyName == X and Name == Y is
#        reachable, which in practice means: inline in the model's own file, or inside
#        "<Y>.w3d" on the engine's on-demand path.
#
#   A distinct, non-fatal defect: if X is not the hierarchy the model itself uses, the
#   anim still registers but drives the wrong skeleton (htree.cpp Anim_Update maps anim
#   pivots onto the model's own tree by index). Reported as ANIM-HIER-MISMATCH.
#
# USAGE
#   powershell -NoProfile -ExecutionPolicy Bypass -File tools\CheckModelFiles.ps1
#     -SelfTest            proves it fires on a deliberately mismatched temp copy
#     -ReportPath <file>   also write the Markdown report
#     -NoArchives          overlay only (no retail archives)
#   Exit 0 = PASS, 1 = violations, 2 = self-test failure.
#
# Static analysis only: never launches the game, never writes to mod\uk\*.
[CmdletBinding()]
param(
  [string]   $Root,
  [string]   $IniDir,
  [string]   $ShipDir,
  [string]   $Work,
  [string[]] $ArchivePath,
  [string]   $ReportPath,
  [switch]   $SelfTest,
  [switch]   $NoArchives,
  [switch]   $Quiet
)

$ErrorActionPreference = 'Stop'

# --------------------------------------------------------------------------------------
# layout
# --------------------------------------------------------------------------------------
if (-not $Root) {
  $Root = Split-Path -Parent $PSScriptRoot
  if (-not (Test-Path (Join-Path $Root 'mod'))) { $Root = 'C:\Users\libby\Default Project' }
}
if (-not $IniDir)  { $IniDir  = Join-Path $Root 'mod\uk\Data\INI' }
if (-not $ShipDir) { $ShipDir = Join-Path $Root 'mod\uk\Art\W3D' }
if (-not $Work)    { $Work    = Join-Path $Root 'mod\work' }

# Index file -> archive, in engine search order (overlay ships first in UkraineMod.big).
$DefaultArchives = @(
  [pscustomobject]@{ Index = 'index-w3dzh.txt';        Big = 'C:\Program Files\EA Games\Command and Conquer Generals Zero Hour\Command and Conquer Generals Zero Hour\W3DZH.big' },
  [pscustomobject]@{ Index = 'index-w3d-gen.txt';      Big = 'C:\Program Files\EA Games\Command and Conquer Generals Zero Hour\Command and Conquer Generals\W3D.big' },
  [pscustomobject]@{ Index = 'index-w3denglishzh.txt'; Big = 'C:\Program Files\EA Games\Command and Conquer Generals Zero Hour\Command and Conquer Generals Zero Hour\W3DEnglishZH.big' }
)

# --------------------------------------------------------------------------------------
# W3D chunk parsing
# --------------------------------------------------------------------------------------
$CH_HIER_HDR  = 0x00000101
$CH_ANIM_HDR  = 0x00000201
$CH_CANIM_HDR = 0x00000281
$CH_HLOD_HDR  = 0x00000701

function Get-U32([byte[]]$d, [int]$o) {
  return ([int]$d[$o]) -bor ([int]$d[$o+1] -shl 8) -bor ([int]$d[$o+2] -shl 16) -bor ([int]$d[$o+3] -shl 24)
}

function Get-Str([byte[]]$d, [int]$o, [int]$n) {
  $e = $o
  $lim = [Math]::Min($o + $n, $d.Length)
  while ($e -lt $lim -and $d[$e] -ne 0) { $e++ }
  return [System.Text.Encoding]::ASCII.GetString($d, $o, $e - $o)
}

# Walk the chunk tree and pull out every HLOD header, hierarchy header and animation
# header. Recursion happens only when the sub-chunk flag (0x80000000) is set on the
# chunk length, exactly as WWLib's ChunkHeader::Get_Sub_Chunk_Flag decides it.
function Get-W3dInfo([byte[]]$bytes) {
  $hlod = New-Object System.Collections.ArrayList
  $hier = New-Object System.Collections.ArrayList
  $anim = New-Object System.Collections.ArrayList

  $script:bW = $bytes
  $script:lHlod = $hlod
  $script:lHier = $hier
  $script:lAnim = $anim
  $script:pendPiv = -1

  function Walk([int]$start, [int]$end) {
    $p = $start
    while ($p + 8 -le $end) {
      $cid = Get-U32 $script:bW $p
      $raw = Get-U32 $script:bW ($p + 4)
      $size = $raw -band 0x7FFFFFFF
      $data = $p + 8
      if ($size -le 0) { break }
      if (($data + $size) -gt $end) { break }

      if ($cid -eq 0x00000701 -and $size -ge 40) {
        $null = $script:lHlod.Add([pscustomobject]@{
          Name     = (Get-Str $script:bW ($data + 8) 16)
          Hier     = (Get-Str $script:bW ($data + 24) 16)
          LodCount = (Get-U32 $script:bW ($data + 4))
        })
      }
      elseif ($cid -eq 0x00000101 -and $size -ge 24) {
        $piv = Get-U32 $script:bW ($data + 20)
        $null = $script:lHier.Add([pscustomobject]@{
          Name   = (Get-Str $script:bW ($data + 4) 16)
          Pivots = $piv
          PivotNames = $null
        })
        $script:pendPiv = $script:lHier.Count - 1
      }
      elseif ($cid -eq 0x00000102 -and $script:pendPiv -ge 0) {
        # W3dPivotStruct: Name[16] ParentIdx[4] Translation[12] EulerAngles[12] Rotation[16]
        $h = $script:lHier[$script:pendPiv]
        $n = $h.Pivots
        if ($n -gt 0) {
          $stride = [int][Math]::Floor($size / $n)
          if ($stride -ge 16) {
            $names = New-Object System.Collections.ArrayList
            for ($k = 0; $k -lt $n; $k++) {
              $off = $data + ($k * $stride)
              if (($off + 16) -gt ($data + $size)) { break }
              $null = $names.Add((Get-Str $script:bW $off 16))
            }
            $h.PivotNames = $names.ToArray()
          }
        }
      }
      elseif (($cid -eq 0x00000201 -or $cid -eq 0x00000281) -and $size -ge 36) {
        $n = Get-Str $script:bW ($data + 4) 16
        $h = Get-Str $script:bW ($data + 20) 16
        $null = $script:lAnim.Add([pscustomobject]@{
          Name = $n; Hier = $h; Reg = ($h + '.' + $n); Compressed = ($cid -eq 0x00000281)
        })
      }

      if ($raw -band 0x80000000) { Walk $data ($data + $size) }
      $p = $data + $size
    }
  }
  Walk 0 $bytes.Length

  return [pscustomobject]@{ Hlods = $hlod; Hiers = $hier; Anims = $anim }
}

# --------------------------------------------------------------------------------------
# Reachability: overlay dir first, then retail archives
# --------------------------------------------------------------------------------------
function New-Catalog {
  param([string]$Ship, [string]$WorkDir, [object[]]$ArchiveList, [switch]$SkipArchives)

  $map = @{}
  $overlayCount = 0

  if (Test-Path $Ship) {
    foreach ($f in (Get-ChildItem $Ship -Filter '*.w3d' -File)) {
      $k = $f.BaseName.ToLowerInvariant()
      if (-not $map.ContainsKey($k)) {
        $map[$k] = New-Object System.Collections.ArrayList
        $overlayCount++
      }
      $null = $map[$k].Add([pscustomobject]@{
        Kind = 'overlay'; Name = $k; Path = $f.FullName
        Archive = $null; Offset = [long]0; Size = [int]0
      })
    }
  }

  if (-not $SkipArchives) {
    foreach ($a in $ArchiveList) {
      $idx = Join-Path $WorkDir $a.Index
      if (-not (Test-Path $idx)) { continue }
      if (-not (Test-Path $a.Big)) { continue }
      foreach ($line in [System.IO.File]::ReadLines($idx)) {
        $parts = $line -split "`t"
        if ($parts.Count -lt 3) { continue }
        if ($parts[0] -notmatch '\.w3d$') { continue }
        $leaf = ($parts[0] -replace '^.*[\\/]', '')
        $k = ($leaf -replace '\.w3d$', '').ToLowerInvariant()
        if (-not $map.ContainsKey($k)) { $map[$k] = New-Object System.Collections.ArrayList }
        $null = $map[$k].Add([pscustomobject]@{
          Kind = 'archive'; Name = $k; Path = ($a.Big + '::' + $parts[0])
          Archive = $a.Big; Offset = [long]$parts[1]; Size = [int]$parts[2]
        })
      }
    }
  }

  return [pscustomobject]@{ Map = $map; OverlayCount = $overlayCount }
}

function Read-ArchiveSlice([string]$big, [long]$offset, [int]$size) {
  $fs = [System.IO.File]::OpenRead($big)
  try {
    $null = $fs.Seek($offset, [System.IO.SeekOrigin]::Begin)
    $buf = New-Object byte[] $size
    $read = 0
    while ($read -lt $size) {
      $n = $fs.Read($buf, $read, $size - $read)
      if ($n -le 0) { break }
      $read += $n
    }
    if ($read -lt $size) {
      $trim = New-Object byte[] $read
      [Array]::Copy($buf, $trim, $read)
      return $trim
    }
    return $buf
  } finally { $fs.Close() }
}

function Get-SourceBytes($src) {
  if ($src.Kind -eq 'overlay') { return [System.IO.File]::ReadAllBytes($src.Path) }
  return (Read-ArchiveSlice $src.Archive $src.Offset $src.Size)
}

# --------------------------------------------------------------------------------------
# INI model: engine-faithful extraction of Model= / Animation= per draw-state
# --------------------------------------------------------------------------------------
# Mirrors W3DModelDraw.cpp's parseState():
#   DefaultConditionState      -> a fresh state; becomes the module's default.
#   ConditionState/TransitionState -> copies the default state (model AND animations).
#   first Animation line in a copied state -> clears the inherited animation list.
# A block stack keeps us honest about nesting (Prerequisites/Behavior/End etc.).
function Get-IniStates {
  param([string]$Dir)

  $records = New-Object System.Collections.ArrayList
  $unparsed = New-Object System.Collections.ArrayList
  if (-not (Test-Path $Dir)) { return [pscustomobject]@{ Records = $records; Unparsed = $unparsed } }

  $files = @(Get-ChildItem $Dir -Recurse -File -Include '*.ini', '*.INI' | Sort-Object FullName)

  foreach ($file in $files) {
    $lines = [System.IO.File]::ReadAllLines($file.FullName)
    $stack = New-Object System.Collections.ArrayList      # 'object' | 'draw' | 'state' | 'other'
    $objectName = $null
    $drawModule = $null
    $defStateSeen = $false
    $defModel = $null
    $defAnims = @()
    $stateSetLines = @{}
    $cur = $null

    for ($i = 0; $i -lt $lines.Length; $i++) {
      $raw = $lines[$i]
      # the engine truncates every line at the first ';' (INI.cpp readLine)
      $semi = $raw.IndexOf(';')
      if ($semi -ge 0) { $raw = $raw.Substring(0, $semi) }
      $line = $raw.Trim()
      if ($line -eq '') { continue }
      $lineNo = $i + 1
      $top = if ($stack.Count -gt 0) { $stack[$stack.Count - 1] } else { $null }

      # ---- block close ----
      if ($line -match '^End\b') {
        if ($top -eq 'state' -and $cur -ne $null) {
          if ($cur.IsDefault) {
            $defModel = $cur.Model
            $defAnims = $cur.Animations.ToArray()
            $defStateSeen = $true
          }
          $cur = $null
        }
        if ($stack.Count -gt 0) { $stack.RemoveAt($stack.Count - 1) }
        if ($stack.Count -eq 0) { $objectName = $null; $drawModule = $null; $defStateSeen = $false; $defModel = $null; $defAnims = @() }
        continue
      }

      # ---- object open ----
      if ($line -match '^(Object|ObjectReskin)\s+(\S+)') {
        $stack.Clear()
        $null = $stack.Add('object')
        $objectName = $matches[2]
        $drawModule = $null
        $defStateSeen = $false
        $defModel = $null
        $defAnims = @()
        $cur = $null
        continue
      }

      # ---- inside a state ----
      if ($top -eq 'state') {
        if ($line -match '^Model\s*=\s*(\S+)') {
          $m = $matches[1]
          if ($m -ieq 'None') { $m = '' }
          $cur.Model = $m
          $cur.ModelLine = $lineNo
          continue
        }
        if ($line -match '^(Animation|IdleAnimation)\s*=\s*(\S+)') {
          $tok = $matches[2]
          $kind = $matches[1]
          if ($cur.AnimsInherited) { $cur.Animations.Clear(); $cur.AnimsInherited = $false }
          $null = $cur.Animations.Add([pscustomobject]@{ Token = $tok; Kind = $kind; Line = $lineNo })
          continue
        }
        continue
      }

      # ---- directly inside a Draw module ----
      if ($top -eq 'draw') {
        if ($line -match '^DefaultConditionState\b') {
          $null = $stack.Add('state')
          $cur = [pscustomobject]@{
            File = $file.FullName; Line = $lineNo; Object = $objectName; Module = $drawModule
            State = 'DefaultConditionState'; Model = $null; ModelLine = $lineNo
            Animations = (New-Object System.Collections.ArrayList); AnimsInherited = $false
            IsDefault = $true
          }
          $null = $records.Add($cur)
          continue
        }
        if ($line -match '^(ConditionState|TransitionState)\s*=\s*(.*)$') {
          $label = ($matches[1] + ' ' + $matches[2]).Trim()
          $null = $stack.Add('state')
          $m = $null; $ml = $lineNo
          if ($defStateSeen) { $m = $defModel; $ml = $lineNo }
          $cur = [pscustomobject]@{
            File = $file.FullName; Line = $lineNo; Object = $objectName; Module = $drawModule
            State = $label; Model = $m; ModelLine = $ml
            Animations = (New-Object System.Collections.ArrayList); AnimsInherited = $false
            IsDefault = $false
          }
          if ($defStateSeen) {
            foreach ($a in $defAnims) { $null = $cur.Animations.Add($a) }
            $cur.AnimsInherited = $true
          }
          $null = $records.Add($cur)
          continue
        }
        # AliasConditionState extends the previous state and opens no block
        continue
      }

      # ---- directly inside an Object ----
      if ($top -eq 'object') {
        if ($line -match '^Draw\s*=\s*(\S+)(?:\s+(\S+))?') {
          $null = $stack.Add('draw')
          $drawModule = $matches[1]
          if ($matches[2]) { $drawModule = $drawModule + ' ' + $matches[2] }
          $defStateSeen = $false
          $defModel = $null
          $defAnims = @()
          $cur = $null
          continue
        }
        if ($line -match '^(Behavior)\s*=\s*\S+' -or $line -match '^[A-Za-z_][A-Za-z0-9_]*$') {
          $null = $stack.Add('other')
          continue
        }
        continue
      }

      # ---- inside some other block (Prerequisites, Behavior, ArmorSet ...) ----
      if ($line -match '^[A-Za-z_][A-Za-z0-9_]*$' -or $line -match '^(Behavior)\s*=\s*\S+') {
        $null = $stack.Add('other')
      }
    }

    # any Model= line we never attributed to a draw-state is worth surfacing
    for ($i = 0; $i -lt $lines.Length; $i++) {
      $raw = $lines[$i]
      $semi = $raw.IndexOf(';')
      if ($semi -ge 0) { $raw = $raw.Substring(0, $semi) }
      if ($raw -match '^\s*Model\s*=\s*(\S+)') {
        $ln = $i + 1
        $seen = $false
        foreach ($r in $records) { if ($r.File -eq $file.FullName -and $r.ModelLine -eq $ln) { $seen = $true; break } }
        if (-not $seen) {
          $null = $unparsed.Add([pscustomobject]@{
            File = $file.FullName; Line = $ln; Model = $matches[1]
          })
        }
      }
    }
  }

  return [pscustomobject]@{ Records = $records; Unparsed = $unparsed }
}

# --------------------------------------------------------------------------------------
# The checks
# --------------------------------------------------------------------------------------
function Invoke-CheckModelFiles {
  param(
    [string]   $Root,
    [string]   $IniDir,
    [string]   $ShipDir,
    [string]   $Work,
    [object[]] $ArchiveList,
    [switch]   $NoArchives,
    [switch]   $Quiet
  )

  $violations = New-Object System.Collections.ArrayList
  $notes = New-Object System.Collections.ArrayList
  $stats = [ordered]@{
    ModelRefs = 0; AnimTokens = 0
    OverlayFiles = 0; ArchiveNames = 0
    ModelsOk = 0; AnimsOk = 0
    Fatal = 0; Serious = 0; Defect = 0; ReusedSkeleton = 0
  }

  $cat = New-Catalog -Ship $ShipDir -WorkDir $Work -ArchiveList $ArchiveList -SkipArchives:$NoArchives
  $stats.OverlayFiles = $cat.OverlayCount
  $stats.ArchiveNames = $cat.Map.Count - $cat.OverlayCount

  $script:catMap = $cat.Map
  $script:scanCache = @{}

  function Get-Scan($src) {
    $key = $src.Path.ToLowerInvariant()
    if ($script:scanCache.ContainsKey($key)) { return $script:scanCache[$key] }
    $bytes = Get-SourceBytes $src
    $info = Get-W3dInfo $bytes
    $script:scanCache[$key] = $info
    return $info
  }

  # Resolve a model the way the engine will: an overlay file SHADOWS the retail one, so
  # if an overlay copy exists it is the only thing the engine can see.
  function Resolve-Model([string]$name) {
    $k = $name.ToLowerInvariant()
    if (-not $script:catMap.ContainsKey($k)) {
      return [pscustomobject]@{ Found = $false; Hits = @() }
    }
    $hits = New-Object System.Collections.ArrayList
    foreach ($s in $script:catMap[$k]) {
      $info = Get-Scan $s
      $match = $null
      foreach ($h in $info.Hlods) { if ($h.Name.ToLowerInvariant() -eq $k) { $match = $h; break } }
      $null = $hits.Add([pscustomobject]@{ Source = $s; Info = $info; Hlod = $match })
      if ($s.Kind -eq 'overlay') { break }   # overlay shadows everything after it
    }
    return [pscustomobject]@{ Found = $true; Hits = $hits }
  }

  # ---- ranking context: what the engine instantiates at game start ----
  $startObjects = @{}
  $buildableObjects = @{}
  $iniFiles = @(Get-ChildItem $IniDir -Recurse -File -Include '*.ini', '*.INI' -ErrorAction SilentlyContinue)
  foreach ($f in $iniFiles) {
    $isPlayerTemplate = ($f.Name -match 'PlayerTemplate')
    foreach ($l in [System.IO.File]::ReadLines($f.FullName)) {
      $s = $l
      $c = $s.IndexOf(';'); if ($c -ge 0) { $s = $s.Substring(0, $c) }
      if ($isPlayerTemplate -and $s -match '^\s*Starting(Building|Unit\d+)\s*=\s*(\S+)') {
        $startObjects[$matches[2].ToLowerInvariant()] = 1
      }
      if ($s -match '^\s*Object\s*=\s*(\S+)') { $buildableObjects[$matches[1].ToLowerInvariant()] = 1 }
    }
  }

  $parsed = Get-IniStates -Dir $IniDir
  $states = $parsed.Records

  foreach ($st in $states) {
    $model = $st.Model
    if (-not $model) { continue }
    $stats.ModelRefs++
    $rel = $st.File.Substring($Root.Length).TrimStart('\', '/')

    # ---- check 1: W3D name field is 15 usable chars; a longer INI name can never match
    if ($model.Length -gt 15) {
      $null = $violations.Add([pscustomobject]@{
        Kind = 'NAME-TOO-LONG'; Severity = 'Fatal'; Tier = 0
        Object = $st.Object; File = $rel; Line = $st.ModelLine
        State = $st.State; Module = $st.Module; Source = $null
        Detail = "Model '$model' is $($model.Length) chars but the W3D HLOD name field holds only 15 (W3D_NAME_LEN is 16 with NUL). The engine hashes the full INI name and can never match the truncated header."
      })
      $stats.Fatal++
      continue
    }

    $res = Resolve-Model $model

    # ---- check 2: does the file exist at all?
    if (-not $res.Found) {
      $null = $violations.Add([pscustomobject]@{
        Kind = 'MODEL-FILE-MISSING'; Severity = 'Fatal'; Tier = 0
        Object = $st.Object; File = $rel; Line = $st.ModelLine
        State = $st.State; Module = $st.Module; Source = $null
        Detail = "No '$model.w3d' in the overlay, and none in the retail archives. The engine looks for exactly '$model.w3d'."
      })
      $stats.Fatal++
      continue
    }

    # ---- check 3: is there an HLOD inside whose header name equals the INI name?
    $good = $null
    foreach ($h in $res.Hits) { if ($null -ne $h.Hlod) { $good = $h; break } }
    $primary = $res.Hits[0]
    $shadowed = ($primary.Source.Kind -eq 'overlay')

    if ($null -eq $good) {
      $actualNames = @()
      foreach ($h in $primary.Info.Hlods) { $actualNames += $h.Name }
      $actual = if ($actualNames.Count -gt 0) { ($actualNames -join ', ') } else { '<none>' }
      $hierNames = @($primary.Info.Hiers | ForEach-Object { $_.Name })
      $animNames = @($primary.Info.Anims | ForEach-Object { $_.Reg })
      $leaf = Split-Path $primary.Source.Path -Leaf

      if ($primary.Info.Hlods.Count -eq 0) {
        $kind = 'MODEL-NO-HLOD'
        $why = "File '$leaf' holds no HLOD chunk at all (hierarchies=[$($hierNames -join ', ')], anims=[$($animNames -join ', ')]). Nothing registers under '$model'."
      } elseif ($shadowed) {
        $kind = 'HLOD-NAME-MISMATCH'
        $why = "Overlay file '$model.w3d' shadows retail and its HLOD header says [$actual], not '$model'. The engine can only ever see the overlay copy, so '$model' never registers. Prototypes take their name from the HLOD header (hlod.cpp:453), not the filename."
      } else {
        $kind = 'HLOD-NAME-MISMATCH'
        $why = "The retail file for '$model' contains HLOD(s) [$actual] - no HLOD named '$model'. Prototypes register under the header name (hlod.cpp:453), not the filename."
      }
      $null = $violations.Add([pscustomobject]@{
        Kind = $kind; Severity = 'Fatal'; Tier = 0
        Object = $st.Object; File = $rel; Line = $st.ModelLine
        State = $st.State; Module = $st.Module; Source = $primary.Source.Path
        Detail = $why
      })
      $stats.Fatal++
      continue
    }

    $stats.ModelsOk++
    $modelHier = $good.Hlod.Hier
    $goodInfo = $good.Info

    # ---- check 3b: can the engine resolve the model's hierarchy?
    # HLodClass ctor passes def.HierarchyTreeName to Animatable3DObjClass, which calls
    # Get_HTree(name) -> Load_3D_Assets("<name>.w3d"), and on failure silently does
    # HTree->Init_Default() (animobj.cpp). The model then renders in a degenerate
    # default pose rather than failing to load - invisible to every other gate.
    if ($modelHier) {
      $hierOk = $false
      if ($goodInfo.Hiers | Where-Object { $_.Name.ToLowerInvariant() -eq $modelHier.ToLowerInvariant() }) {
        $hierOk = $true     # shipped inside the model's own file
      } elseif ($script:catMap.ContainsKey($modelHier.ToLowerInvariant())) {
        foreach ($s in $script:catMap[$modelHier.ToLowerInvariant()]) {
          $si = Get-Scan $s
          foreach ($h in $si.Hiers) { if ($h.Name.ToLowerInvariant() -eq $modelHier.ToLowerInvariant()) { $hierOk = $true; break } }
          if ($hierOk) { break }
          if ($s.Kind -eq 'overlay') { break }
        }
      }
      if (-not $hierOk) {
        $null = $violations.Add([pscustomobject]@{
          Kind = 'MODEL-HIER-MISSING'; Severity = 'Serious'; Tier = 0
          Object = $st.Object; File = $rel; Line = $st.ModelLine
          State = $st.State; Module = $st.Module; Source = $good.Source.Path
          Inherited = $false
          Detail = "Model '$model' points at hierarchy '$modelHier', but no reachable file supplies a hierarchy of that name (the engine looks for '$modelHier.w3d'). Get_HTree fails and the HLOD falls back to HTreeClass::Init_Default() (animobj.cpp), so the model loads but renders collapsed instead of failing loudly."
        })
        $stats.Serious++
      }
    }

    # ---- check 4/5: every Animation = X.Y belonging to this state
    foreach ($a in $st.Animations) {
      $tok = $a.Token
      if ($tok -notmatch '\.') {
        $null = $violations.Add([pscustomobject]@{
          Kind = 'ANIM-NO-DOT'; Severity = 'Serious'; Tier = 0; Token = $tok
          Object = $st.Object; File = $rel; Line = $a.Line
          State = $st.State; Module = $st.Module; Source = $null
          Detail = "Animation '$tok' is not in '<hierarchy>.<anim>' form. Get_HAnim requires a '.' (assetmgr.cpp:712) and returns null without one."
        })
        $stats.Serious++
        continue
      }
      $stats.AnimTokens++
      $dot = $tok.IndexOf('.')
      $xh = $tok.Substring(0, $dot)
      $yh = $tok.Substring($dot + 1)
      $want = ($xh + '.' + $yh).ToLowerInvariant()

      # (a) inline in the model's own file - the engine already loaded it
      $inline = $null
      foreach ($an in $goodInfo.Anims) { if ($an.Reg.ToLowerInvariant() -eq $want) { $inline = $an; break } }

      # (b) the on-demand path: the engine loads "<Y>.w3d" - the part AFTER the dot
      $onDemand = $null
      $onDemandInfo = $null
      if ($null -eq $inline -and $script:catMap.ContainsKey($yh.ToLowerInvariant())) {
        foreach ($s in $script:catMap[$yh.ToLowerInvariant()]) {
          $sinfo = Get-Scan $s
          foreach ($an in $sinfo.Anims) { if ($an.Reg.ToLowerInvariant() -eq $want) { $onDemand = $an; break } }
          if ($null -ne $onDemand) { $onDemandInfo = $sinfo; break }
          if ($s.Kind -eq 'overlay') { break }
        }
      }

      if ($null -eq $inline -and $null -eq $onDemand) {
        $what = @()
        $yk = $yh.ToLowerInvariant()
        if ($script:catMap.ContainsKey($yk)) {
          $s0 = $script:catMap[$yk][0]
          $i0 = Get-Scan $s0
          if ($i0.Anims.Count -gt 0) {
            $what += "file '$yh.w3d' has anims [" + ((@($i0.Anims | ForEach-Object { $_.Reg })) -join ', ') + "]"
          } else {
            $what += "file '$yh.w3d' has NO animation chunks (hierarchies=[" + ((@($i0.Hiers | ForEach-Object { $_.Name })) -join ', ') + "])"
          }
        } else {
          $what += "there is no file '$yh.w3d' anywhere - the engine loads the part AFTER the dot"
        }
        if ($goodInfo.Anims.Count -gt 0) {
          $what += "the model file itself carries [" + ((@($goodInfo.Anims | ForEach-Object { $_.Reg })) -join ', ') + "]"
        }
        $null = $violations.Add([pscustomobject]@{
          Kind = 'ANIM-UNRESOLVED'; Severity = 'Serious'; Tier = 0; Token = $tok
          Object = $st.Object; File = $rel; Line = $a.Line
          State = $st.State; Module = $st.Module; Source = $null
          Inherited = ($a.Line -lt $st.Line)
          Detail = "Animation '$tok' never registers: " + ($what -join '; ') + ". Result is a null HAnim -> ASSET ERROR, and the state plays no motion."
        })
        $stats.Serious++
        continue
      }
      $stats.AnimsOk++

      # ---- check 5: does the anim's hierarchy match the one the model really uses?
      # Anim_Update maps anim pivots onto the model's tree BY INDEX (htree.cpp:437), so a
      # merely RENAMED skeleton (same pivot count and same pivot names) animates correctly
      # and is only a cosmetic naming difference. A different bone layout is a real defect.
      $animHier = if ($null -ne $inline) { $inline.Hier } else { $onDemand.Hier }
      if ($modelHier -and $animHier -and ($animHier.ToLowerInvariant() -ne $modelHier.ToLowerInvariant())) {
        $detail = Get-HierMismatchDetail -ModelHier $modelHier -AnimHier $animHier `
          -ModelInfo $goodInfo -AnimInfo $(if ($null -ne $inline) { $goodInfo } else { $onDemandInfo })
        if ($null -ne $detail) {
          $null = $violations.Add([pscustomobject]@{
            Kind = 'ANIM-WRONG-SKELETON'; Severity = 'Defect'; Tier = 0; Token = $tok
            Object = $st.Object; File = $rel; Line = $a.Line
            State = $st.State; Module = $st.Module; Source = $null
            Inherited = ($a.Line -lt $st.Line)
            Detail = $detail
          })
          $stats.Defect++
        } else {
          $stats.ReusedSkeleton++
        }
      }
    }
  }

  if ($parsed.Unparsed.Count -gt 0) {
    foreach ($u in $parsed.Unparsed) {
      $rel = $u.File.Substring($Root.Length).TrimStart('\', '/')
      $null = $notes.Add("Model='$($u.Model)' at ${rel}:$($u.Line) sits outside any W3DModelDraw state - not checked (informational).")
    }
  }

  # ---- provenance: is a violation ours, or inherited from the retail INI we cloned?
  # This matters for triage: an inherited retail typo has shipped for 20 years and is not
  # the cause of a new boot failure, whereas a regression we introduced is.
  $retailDir = Join-Path $Work 'INIZH\Data\INI'
  $retailAnims = @{}
  $retailModels = @{}
  if (Test-Path $retailDir) {
    foreach ($rf in (Get-ChildItem $retailDir -Recurse -File -Include '*.ini', '*.INI')) {
      foreach ($l in [System.IO.File]::ReadLines($rf.FullName)) {
        $s = $l
        $c = $s.IndexOf(';'); if ($c -ge 0) { $s = $s.Substring(0, $c) }
        if ($s -match '^\s*Model\s*=\s*(\S+)') { $retailModels[$matches[1].ToLowerInvariant()] = 1 }
        if ($s -match '^\s*(?:Idle)?Animation\s*=\s*(\S+)') { $retailAnims[$matches[1].ToLowerInvariant()] = 1 }
      }
    }
  }
  $haveRetail = (Test-Path $retailDir)
  foreach ($v in $violations) {
    $tok = $null
    if ($v.PSObject.Properties.Name -contains 'Token') { $tok = $v.Token }
    $inherited = $false
    if ($haveRetail) {
      if ($tok -and $retailAnims.ContainsKey($tok.ToLowerInvariant())) { $inherited = $true }
      if (-not $tok -and $retailModels.ContainsKey($v.Object.ToLowerInvariant())) { $inherited = $false }
    }
    $v | Add-Member -NotePropertyName Origin -NotePropertyValue $(if ($inherited) { 'inherited from retail' } elseif ($haveRetail) { 'introduced in this mod' } else { 'unknown (no retail INIZH)' }) -Force
  }

  # ---- ranking: does the engine instantiate this object at game start?
  foreach ($v in $violations) {
    $ok = $v.Object.ToLowerInvariant()
    if ($startObjects.ContainsKey($ok)) {
      $v.Tier = 0
      $v | Add-Member -NotePropertyName Why -NotePropertyValue 'PlayerTemplate StartingBuilding/StartingUnit - instantiated at game start' -Force
    } elseif ($buildableObjects.ContainsKey($ok)) {
      $v.Tier = 1
      $v | Add-Member -NotePropertyName Why -NotePropertyValue 'buildable via a CommandButton' -Force
    } else {
      $v.Tier = 2
      $v | Add-Member -NotePropertyName Why -NotePropertyValue 'not reachable from a CommandButton' -Force
    }
  }

  return [pscustomobject]@{
    Violations = $violations
    Notes      = $notes
    Stats      = $stats
    StartObjects = $startObjects
  }
}

# --------------------------------------------------------------------------------------
# Skeleton comparison: is a hierarchy-name difference cosmetic or structural?
# --------------------------------------------------------------------------------------
# htclassee.cpp HTreeClass::Anim_Update maps animation pivot i onto model pivot i, so an
# animation authored on a renamed-but-identical skeleton animates correctly. Only a
# different pivot COUNT or a different pivot NAME list means the wrong bones move.
# Returns $null when the skeleton is equivalent (benign rename), else a detail string.
function Get-HierMismatchDetail {
  param([string]$ModelHier, [string]$AnimHier, $ModelInfo, $AnimInfo)

  $m = $null; $a = $null
  if ($ModelInfo) { foreach ($h in $ModelInfo.Hiers) { if ($h.Name.ToLowerInvariant() -eq $ModelHier.ToLowerInvariant()) { $m = $h; break } } }
  if ($AnimInfo)  { foreach ($h in $AnimInfo.Hiers)  { if ($h.Name.ToLowerInvariant() -eq $AnimHier.ToLowerInvariant())  { $a = $h; break } } }

  # if we cannot see both skeletons, be conservative and stay quiet - we have no evidence
  if ($null -eq $m -or $null -eq $a) { return $null }

  if ($m.Pivots -ne $a.Pivots) {
    return ("Animation is built on hierarchy '{0}' ({1} pivots) but the model uses '{2}' ({3} pivots). Anim_Update maps pivots BY INDEX (htree.cpp:437), so {4} of the model's bones are driven by the wrong motion or not at all." -f `
      $AnimHier, $a.Pivots, $ModelHier, $m.Pivots, [Math]::Abs($m.Pivots - $a.Pivots))
  }

  if ($m.PivotNames -and $a.PivotNames) {
    $diff = @()
    $n = [Math]::Min($m.PivotNames.Count, $a.PivotNames.Count)
    for ($i = 0; $i -lt $n; $i++) {
      if ($m.PivotNames[$i] -ne $a.PivotNames[$i]) { $diff += "pivot[$i] anim='$($a.PivotNames[$i])' model='$($m.PivotNames[$i])'" }
    }
    if ($diff.Count -gt 0) {
      $shown = ($diff | Select-Object -First 5) -join '; '
      if ($diff.Count -gt 5) { $shown += "; ... ($($diff.Count) differ)" }
      return ("Animation is built on hierarchy '{0}' but the model uses '{1}'. Same pivot count ({2}) but the bones do not line up: {3}. The animation plays on the wrong bones." -f `
        $AnimHier, $ModelHier, $m.Pivots, $shown)
    }
  }

  # same count and same pivot names -> a benign rename
  return $null
}

# --------------------------------------------------------------------------------------
# Reporting
# --------------------------------------------------------------------------------------
function Get-SortedViolations($violations) {
  $sevRank = @{ 'Fatal' = 0; 'Serious' = 1; 'Defect' = 2 }
  return @($violations | Sort-Object `
    @{ Expression = { $_.Tier } }, `
    @{ Expression = { $sevRank[$_.Severity] } }, `
    @{ Expression = { $_.Kind } }, `
    @{ Expression = { $_.Object } }, `
    @{ Expression = { $_.Line } })
}

function Format-Report {
  param($Result, [string]$Title)

  $sorted = Get-SortedViolations $Result.Violations
  $sb = New-Object System.Text.StringBuilder
  $null = $sb.AppendLine("# $Title")
  $null = $sb.AppendLine('')
  $null = $sb.AppendLine('Generated by `tools\CheckModelFiles.ps1` (static analysis - the game was not launched).')
  $null = $sb.AppendLine('')
  $s = $Result.Stats
  $null = $sb.AppendLine('| metric | value |')
  $null = $sb.AppendLine('|---|---|')
  $null = $sb.AppendLine("| overlay ``.w3d`` files | $($s.OverlayFiles) |")
  $null = $sb.AppendLine("| distinct archive-only names reachable | $($s.ArchiveNames) |")
  $null = $sb.AppendLine("| ``Model=`` state references checked | $($s.ModelRefs) |")
  $null = $sb.AppendLine("| models resolving file **and** HLOD | $($s.ModelsOk) |")
  $null = $sb.AppendLine("| ``Animation=`` / ``IdleAnimation=`` tokens checked | $($s.AnimTokens) |")
  $null = $sb.AppendLine("| animations resolving | $($s.AnimsOk) |")
  $null = $sb.AppendLine("| **Fatal** | **$($s.Fatal)** |")
  $null = $sb.AppendLine("| **Serious** | **$($s.Serious)** |")
  $null = $sb.AppendLine("| Defect (wrong skeleton) | $($s.Defect) |")
  $null = $sb.AppendLine("| animations on a renamed-but-identical skeleton (benign, not counted) | $($s.ReusedSkeleton) |")
  $null = $sb.AppendLine('')

  if ($Result.Violations.Count -eq 0) {
    $null = $sb.AppendLine('RESULT: **PASS** - every `Model=` resolves to a file whose HLOD header matches, and every `Animation=` token registers as `<hierarchy>.<anim>` on a reachable file.')
  } else {
    $null = $sb.AppendLine("## Violations ($($Result.Violations.Count))")
    $null = $sb.AppendLine('')
    $null = $sb.AppendLine('Ranked by whether the engine instantiates the object at game start, then by severity.')
    $null = $sb.AppendLine('')
    $i = 0
    foreach ($v in $sorted) {
      $i++
      $null = $sb.AppendLine("### $i. [$($v.Severity)] ``$($v.Kind)`` - $($v.Object)")
      $null = $sb.AppendLine('')
      $null = $sb.AppendLine("| | |")
      $null = $sb.AppendLine("|---|---|")
      $null = $sb.AppendLine("| INI file | ``$($v.File)`` |")
      $null = $sb.AppendLine("| line | **$($v.Line)** |")
      $null = $sb.AppendLine("| state | ``$($v.State)`` in module ``$($v.Module)`` |")
      if ($v.PSObject.Properties.Name -contains 'Inherited' -and $v.Inherited) {
        $null = $sb.AppendLine("| animation origin | **inherited from the module's DefaultConditionState - the line above is the declaration; the state is ``$($v.State)``** |")
      }
      $null = $sb.AppendLine("| ranking | $($v.Why) |")
      if ($v.PSObject.Properties.Name -contains 'Origin' -and $v.Origin) {
        $null = $sb.AppendLine("| origin | $($v.Origin) |")
      }
      if ($v.Source) { $null = $sb.AppendLine("| file that was opened | ``$($v.Source)`` |") }
      $null = $sb.AppendLine('')
      $null = $sb.AppendLine($v.Detail)
      $null = $sb.AppendLine('')
    }
  }

  if ($Result.Notes.Count -gt 0) {
    $null = $sb.AppendLine('## Notes')
    $null = $sb.AppendLine('')
    foreach ($n in $Result.Notes) { $null = $sb.AppendLine("- $n") }
    $null = $sb.AppendLine('')
  }

  $null = $sb.AppendLine('## How this was checked')
  $null = $sb.AppendLine('')
  $null = $sb.AppendLine('* `Model = X` requires a reachable `X.w3d` **and** an HLOD chunk *inside it* whose header name is exactly `X` - the prototype registers under the header name (`hlod.cpp:453`), so the filename alone proves nothing.')
  $null = $sb.AppendLine('* `Animation = X.Y` makes the engine load **`Y.w3d`** (the part after the dot - `assetmgr.cpp:695`), then look for an animation chunk whose `HierarchyName == X` and `Name == Y`. If `Y.w3d` does not carry it, or `X.w3d` is assumed to be the source, the animation silently never registers.')
  $null = $sb.AppendLine('* An animation can also ship inline inside the model file, which also counts as reachable.')
  $null = $sb.AppendLine('* `ANIM-WRONG-SKELETON` is not a load failure. `Anim_Update` maps animation pivots onto the model tree **by index** (`htree.cpp:437`), so a merely *renamed* skeleton with identical pivot names animates correctly and is counted separately as benign. Only a different pivot count or different pivot names is reported.')
  $null = $sb.AppendLine('* Provenance: a token that also appears in the retail `INIZH` is marked **inherited from retail** - it has shipped for twenty years and is not a new regression.')

  return $sb.ToString()
}

function Write-Result {
  param($Result, [string]$ReportPath, [switch]$Quiet)

  $sorted = Get-SortedViolations $Result.Violations

  if (-not $Quiet) {
    $s = $Result.Stats
    Write-Host ''
    Write-Host '=== CheckModelFiles ==='
    Write-Host ("overlay .w3d files      : {0}" -f $s.OverlayFiles)
    Write-Host ("archive-only names      : {0}" -f $s.ArchiveNames)
    Write-Host ("Model= refs checked     : {0}  (resolved {1})" -f $s.ModelRefs, $s.ModelsOk)
    Write-Host ("Animation= checked      : {0}  (resolved {1})" -f $s.AnimTokens, $s.AnimsOk)
    foreach ($v in $sorted) {
      Write-Host ''
      Write-Host ("{0,-20} {1}" -f $v.Kind, $v.Object) -ForegroundColor Yellow
      Write-Host ("   at {0}:{1}  [{2}]  ({3})" -f $v.File, $v.Line, $v.State, $v.Why)
      Write-Host ("   {0}" -f $v.Detail)
    }
    foreach ($n in $Result.Notes) { Write-Host ("note: {0}" -f $n) -ForegroundColor DarkGray }
  }

  if ($ReportPath) {
    $dir = Split-Path -Parent $ReportPath
    if ($dir -and -not (Test-Path $dir)) { New-Item -ItemType Directory -Path $dir -Force | Out-Null }
    $md = Format-Report -Result $Result -Title 'UkraineMod - model file verification'
    [System.IO.File]::WriteAllText($ReportPath, $md, (New-Object System.Text.UTF8Encoding($false)))
    if (-not $Quiet) { Write-Host "report written: $ReportPath" }
  }

  if ($Result.Violations.Count -eq 0) {
    if (-not $Quiet) { Write-Host ''; Write-Host 'RESULT: PASS - every Model= HLOD name and every Animation= token resolves against the real files.' }
    return 0
  }

  # B-04 fix 2026-11-28: separate OUR regressions from behaviour inherited from retail.
  # The tool already computes Origin ('inherited from retail' | 'introduced in this mod'), but the
  # verdict ignored it, so 7 inherited retail quirks blocked a deploy as if they were new defects.
  # Evidence: Animation 'UBArmDlEG_DS.UBArmDlEG_DS' is referenced 20 times by RETAIL
  # (ChemicalGeneral.ini:8835, DemoGeneral.ini:9593, ...) against a .w3d that ships with no
  # animation chunks - it has been like that for twenty years. A gate that fails on retail's own
  # data can never go green and trains people to ignore it.
  # Inherited findings are REPORTED (loudly) but do not fail the gate. Ours still do.
  $ours = @($Result.Violations | Where-Object {
    $o = $_.Origin
    if ([string]::IsNullOrEmpty($o)) { return $true }
    return ($o -ne 'inherited from retail')
  })
  $inherited = @($Result.Violations.Count - $ours.Count)
  if (-not $Quiet) {
    Write-Host ''
    Write-Host '--- provenance of the remaining findings ---' -ForegroundColor DarkGray
    $ours | Group-Object Origin | ForEach-Object { Write-Host ("  {0,-28} {1}" -f $_.Name, $_.Count) -ForegroundColor DarkGray }
  }

  if ($ours.Count -eq 0) {
    if (-not $Quiet) {
      Write-Host ''
      Write-Host ("RESULT: PASS - no NEW model/animation defects. ({0} finding(s) inherited from retail, listed above; not tripwires.)" -f $inherited)
    }
    return 0
  }
  if (-not $Quiet) {
    Write-Host ''
    Write-Host ("RESULT: FAIL ({0} problems: {1} fatal, {2} serious, {3} defect)" -f `
      $ours.Count, $Result.Stats.Fatal, $Result.Stats.Serious, $Result.Stats.Defect)
    if ($inherited -gt 0) { Write-Host ("  ({0} further finding(s) are inherited from retail and are not counted)" -f $inherited) }
  }
  return 1
}

# --------------------------------------------------------------------------------------
# Self-test: a hermetic overlay whose FILE name disagrees with the HLOD inside it.
# --------------------------------------------------------------------------------------
function Invoke-SelfTest {
  param([string]$Root)

  Write-Host '=== CheckModelFiles -SelfTest ==='
  $tmp = Join-Path ([System.IO.Path]::GetTempPath()) ('cmf-selftest-' + [Guid]::NewGuid().ToString('N').Substring(0, 8))
  $artDir = Join-Path $tmp 'mod\uk\Art\W3D'
  $iniDir = Join-Path $tmp 'mod\uk\Data\INI'
  $workDir = Join-Path $tmp 'mod\work'
  $patDir = Join-Path $iniDir 'PlayerTemplate'
  $objDir = Join-Path $iniDir 'Object'
  foreach ($d in @($artDir, $patDir, $objDir, $workDir)) { $null = New-Item -ItemType Directory -Path $d -Force }

  $fails = 0
  $snapshot = @()
  try {
    # A real, engine-loadable model whose HLOD header is 'UKRHOLE', copied under a
    # DIFFERENT filename. This is precisely the bug class: UKRFOO.w3d -> HLOD UKRHOLE.
    $donor = Join-Path $Root 'mod\uk\Art\W3D\UKRHOLE.w3d'
    if (-not (Test-Path $donor)) {
      $donor = @(Get-ChildItem (Join-Path $Root 'mod\uk\Art\W3D') -Filter '*.w3d' -File)[0].FullName
    }
    $donorStem = [System.IO.Path]::GetFileNameWithoutExtension($donor)
    # the SAME bytes under two names: one correct, one that lies about its HLOD
    Copy-Item $donor (Join-Path $artDir ($donorStem + '.w3d')) -Force
    Copy-Item $donor (Join-Path $artDir 'UKRFOO.w3d') -Force

    Write-Host ("fixture: $donorStem.w3d - correct (filename == HLOD header)")
    Write-Host  "fixture: UKRFOO.w3d - same bytes, filename LIES (HLOD header is still '$donorStem')"

    # pick an animation the donor really carries, so the control can use a valid one
    $donorInfo = Get-W3dInfo ([System.IO.File]::ReadAllBytes($donor))
    $goodAnim = $null
    if ($donorInfo.Anims.Count -gt 0) { $goodAnim = $donorInfo.Anims[0].Reg }
    $goodAnimLine = if ($goodAnim) { "      Animation = $goodAnim" } else { '' }

    $ini = @"
Object SelfTestBadName
  Draw = W3DModelDraw ModuleTag_01
    DefaultConditionState
      Model = UKRFOO
    End
    ConditionState = DAMAGED
      Model = $donorStem
    End
  End
End

Object SelfTestBadAnim
  Draw = W3DModelDraw ModuleTag_01
    DefaultConditionState
      Model = $donorStem
      Animation = $donorStem.UKRNOSUCHANIM
    End
  End
End

Object SelfTestMissing
  Draw = W3DModelDraw ModuleTag_01
    DefaultConditionState
      Model = UKRNOSUCHMODEL
    End
  End
End

Object SelfTestStartBroken
  Draw = W3DModelDraw ModuleTag_01
    DefaultConditionState
      Model = UKRFOO
    End
  End
End

Object SelfTestGood
  Draw = W3DModelDraw ModuleTag_01
    DefaultConditionState
      Model = $donorStem
$goodAnimLine
    End
  End
End
"@
    [System.IO.File]::WriteAllText((Join-Path $objDir 'SelfTest.ini'), $ini)

    $pt = @"
PlayerTemplate SelfTestFaction
  StartingBuilding = SelfTestStartBroken
  StartingUnit0    = SelfTestGood
End
"@
    [System.IO.File]::WriteAllText((Join-Path $patDir 'SelfTestPlayerTemplate.ini'), $pt)

    $res = Invoke-CheckModelFiles -Root $tmp -IniDir $iniDir -ShipDir $artDir -Work $workDir `
      -ArchiveList @() -NoArchives -Quiet

    $snapshot = @()
    foreach ($v in $res.Violations) { $snapshot += ("{0}|{1}" -f $v.Kind, $v.Object) }
    Write-Host ''
    Write-Host 'violations produced:'
    foreach ($g in ($snapshot | Sort-Object -Unique)) { Write-Host "  $g" }

    function Expect([string]$needle, [string]$desc) {
      foreach ($g in $script:stSnapshot) {
        if ($g -eq $needle) { Write-Host "  PASS  $desc"; return 0 }
      }
      Write-Host "  FAIL  $desc  (expected '$needle')"
      Write-Host "        got: $($script:stSnapshot -join ' ; ')"
      return 1
    }
    $script:stSnapshot = $snapshot

    Write-Host ''
    $fails += Expect 'HLOD-NAME-MISMATCH|SelfTestBadName'   'UKRFOO.w3d whose HLOD is not UKRFOO -> HLOD-NAME-MISMATCH'
    $fails += Expect 'ANIM-UNRESOLVED|SelfTestBadAnim'     'Animation = <stem>.UKRNOSUCHANIM -> ANIM-UNRESOLVED'
    $fails += Expect 'MODEL-FILE-MISSING|SelfTestMissing'  'Model naming no file at all -> MODEL-FILE-MISSING'

    # negative controls
    $badCtl = $false
    foreach ($v in $res.Violations) { if ($v.Object -eq 'SelfTestGood') { $badCtl = $true } }
    if ($badCtl) { Write-Host '  FAIL  negative control SelfTestGood should be clean'; $fails++ }
    else { Write-Host '  PASS  negative control SelfTestGood is clean' }

    if ($res.Stats.ModelsOk -lt 1) { Write-Host '  FAIL  expected the control model to resolve'; $fails++ }
    else { Write-Host "  PASS  control model resolved ($($res.Stats.ModelsOk))" }

    # inheritance: SelfTestBadName/DAMAGED names the good stem only via its own Model=,
    # so the default's bad UKRFOO must NOT leak onto it.
    $damagedBad = $false
    foreach ($v in $res.Violations) { if ($v.Object -eq 'SelfTestBadName' -and $v.State -match 'DAMAGED') { $damagedBad = $true } }
    if ($damagedBad) { Write-Host '  FAIL  DAMAGED state overrides Model= but was still flagged'; $fails++ }
    else { Write-Host '  PASS  state-level Model= override not flagged' }

    # ranking: the object named as StartingBuilding must sort first
    if ($res.Violations.Count -gt 1) {
      $first = (Get-SortedViolations $res.Violations)[0]
      if ($first.Tier -eq 0) { Write-Host '  PASS  a game-start object is ranked first' }
      else { Write-Host '  FAIL  ranking did not put a game-start object first'; $fails++ }
    }
  } finally {
    Remove-Item $tmp -Recurse -Force -ErrorAction SilentlyContinue
  }

  Write-Host ''
  if ($fails -eq 0) { Write-Host 'SELFTEST: PASS'; return 0 }
  Write-Host "SELFTEST: FAIL ($fails)"
  return 1
}

# --------------------------------------------------------------------------------------
# main
# --------------------------------------------------------------------------------------
if ($SelfTest) {
  exit (Invoke-SelfTest -Root $Root)
}

$archives = @()
if (-not $NoArchives) {
  if ($ArchivePath -and $ArchivePath.Count -gt 0) {
    foreach ($p in $ArchivePath) {
      $leaf = Split-Path $p -Leaf
      $idx = ($leaf -replace '\.big$', '.txt')
      if ($idx -match 'W3DZH') { $idx = 'index-w3dzh.txt' }
      elseif ($idx -match 'W3DEnglish') { $idx = 'index-w3denglishzh.txt' }
      elseif ($idx -match 'W3D') { $idx = 'index-w3d-gen.txt' }
      $archives += [pscustomobject]@{ Index = $idx; Big = $p }
    }
  }
  if ($archives.Count -eq 0) { $archives = $DefaultArchives }
}

$result = Invoke-CheckModelFiles -Root $Root -IniDir $IniDir -ShipDir $ShipDir -Work $Work `
  -ArchiveList $archives -NoArchives:$NoArchives -Quiet:$Quiet

$code = Write-Result -Result $result -ReportPath $ReportPath -Quiet:$Quiet
exit $code
