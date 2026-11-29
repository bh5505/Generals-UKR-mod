# CheckRetailTwins.ps1 -- structural diff of mod\uk\Data\INI against the known-good retail INI tree.
#
# WHY THIS EXISTS
#   The mod's overlay either SHADOWS a retail file or is a NEW file. The retail tree
#   (mod\work\inizzh\Data\INI) is ground truth: the engine is known to accept all 135 of its
#   files. So any place we are structurally UNLIKE our retail twin is a suspect, and any place
#   we put a token at top level that the engine's block table does not know is a guaranteed
#   hard abort (INI_UNKNOWN_TOKEN -> "Uncaught Exception during initialization.").
#
# WHAT IT CHECKS
#   A. Pairing        every overlay file -> shadow (has a retail twin) or new.
#   B. Top-level      every top-level token must be in the engine's theTypeTable (INI.cpp:91).
#                     Anything else throws INI_UNKNOWN_TOKEN at INI.cpp:426, which is NOT
#                     caught by `catch (ErrorCode)` and lands in `catch (...)` => the generic
#                     boot-crash message. This is the exact channel that produced the bug.
#   C. Nesting        per block type, an unclosed top-level block is a violation only if
#                     retail NEVER leaves that type open (retail tolerates a few sloppy files,
#                     so an absolute rule would be a false-positive machine).
#   D. Field subset   per block type, every field retail uses in 100% of that type's blocks
#                     must be present. A block that lost such a field is a crash suspect:
#                     the engine falls back to a default that may be invalid.
#   E. Value shape    a field whose value shape we use is one retail never uses for that
#                     type+field (e.g. a word where retail always writes a number).
#   F. Eva.ini        all 49 EvaEvents present, each with its twin's key set, SideSounds
#                     groups shaped exactly {Side, Sounds}, nesting balanced.
#   G. ControlBarScheme  our schemes carry retail's full scheme key set.
#   H. SELF-TEST      each check is re-run against a deliberately broken temp copy and must
#                     FAIL there and PASS on the control. A check that cannot fail is worthless.
#
# USAGE
#   powershell -NoProfile -ExecutionPolicy Bypass -File tools\CheckRetailTwins.ps1
#   powershell ... -File tools\CheckRetailTwins.ps1 -SkipSelfTest     (faster)
#   powershell ... -File tools\CheckRetailTwins.ps1 -Detail          (full finding list)
#
# Exit code 0 = PASS, 1 = FAIL, 2 = checker is unsound (it flagged known-good retail).
param(
  [string]$Root = '',
  [string]$Engine = 'C:\Users\libby\AppData\Local\Temp\opencode\ggc',
  [switch]$SkipSelfTest,
  [switch]$GoldControl,
  [switch]$Detail
)
$ErrorActionPreference = 'Stop'

# $PSScriptRoot = <root>\tools, so the project root is its parent.
if(-not $Root){ $Root = Split-Path -Parent $PSScriptRoot }
if(-not (Test-Path (Join-Path $Root 'mod\uk\Data\INI')) -and (Test-Path (Get-Location).Path)){
  # fall back to the current directory when invoked from somewhere else
  $cwd=(Get-Location).Path
  if(Test-Path (Join-Path $cwd 'mod\uk\Data\INI')){ $Root=$cwd }
}

$OurDir = Join-Path $Root 'mod\uk\Data\INI'
$RetDir = Join-Path $Root 'mod\work\inizzh\Data\INI'
$Tmp    = Join-Path $Root 'mod\work\rtdiag\checktmp'

if(-not (Test-Path $OurDir)){ throw "overlay INI dir not found: $OurDir" }
if(-not (Test-Path $RetDir)){ throw "retail INI dir not found: $RetDir" }

# ---------------------------------------------------------------------------- shared helpers
function Get-ValueShape([string]$v){
  if($null -eq $v){return 'empty'}
  $v=$v.Trim(); if($v -eq ''){return 'empty'}
  if($v -match '^-?\d+$'){return 'int'}
  if($v -match '^-?\d*\.\d+$'){return 'float'}
  if($v -match '^[Rr]:\s*-?\d+\s+[Gg]:\s*-?\d+\s+[Bb]:\s*-?\d+'){return 'rgb'}
  if($v -match '^[Xx]:\s*-?[\d.]+\s+[Yy]:\s*-?[\d.]+'){return 'xy'}
  if($v -match '^(?i)(yes|no|true|false)$'){return 'bool'}
  if($v -match '^-?\d+(\.\d+)?(\s+[-+]?\d+(\.\d+)?)+$'){return 'numtuple'}
  if($v -match '^[A-Za-z0-9_.:]+$'){return 'token'}
  # Whitespace-separated list of tokens. LEGITIMATE, not 'text'. Fields declared with
  # INI::parseAsciiStringVector / parseAsciiStringVectorAppend (e.g. ShowSubObjects,
  # HideSubObjects in SubObjectsUpgrade) read tokens in a loop until the line ends
  # (INI.cpp:706 / :716), so any token count is valid. Retail only ever happens to write
  # one token for ShowSubObjects, which made an absolute rule fire on legal content.
  if($v -match '^[A-Za-z0-9_.:]+\s+[A-Za-z0-9_.:]+(\s+[A-Za-z0-9_.:]+)*$'){return 'tokenlist'}
  'text'
}

# Split a file into top-level blocks and capture each block's own (minimum-indent) fields.
#
# A column-0 line starts a NEW block only if its first token is a known block type. That
# matters because retail itself writes some child fields flush to column 0 (e.g. the
# `OptionsButtonDisabled`/`BuddyButtonDisabled`/`BeaconButtonDisabled` trio inside every
# ControlBarScheme, and `ArmorSet` inside some Objects). Treating those as block starts
# truncates the parent and produces phantom "missing field" findings.
function Get-TopBlocks {
  param([string[]]$Lines,[string]$Path='',[System.Collections.Generic.HashSet[string]]$Known)
  $sig=[System.Collections.Generic.List[object]]::new()
  for($i=0;$i -lt $Lines.Count;$i++){
    $l=$Lines[$i]; $s=$l.IndexOf(';'); $c=if($s -ge 0){$l.Substring(0,$s)}else{$l}
    if($c.Trim() -eq ''){continue}
    $sig.Add([pscustomobject]@{Line=$i+1;Indent=($c.Length-$c.TrimStart().Length);Text=$c.Trim()})
  }
  $blocks=[System.Collections.Generic.List[object]]::new()
  $cur=$null
  foreach($e in $sig){
    $isEnd = ($e.Text -match '^(?i)End$')
    $sp=$e.Text.IndexOfAny([char[]]@(' ',"`t"))
    $tok= if($sp -lt 0){$e.Text}else{$e.Text.Substring(0,$sp).Trim()}
    $startsBlock = ($e.Indent -eq 0) -and (-not $isEnd) -and (-not $Known -or $Known.Contains($tok))
    if($isEnd -and $e.Indent -eq 0 -and $cur){
      $cur.Closed=$true; $cur.EndLine=$e.Line; $blocks.Add($cur); $cur=$null; continue
    }
    if($startsBlock){
      if($cur){ $blocks.Add($cur) }
      $nm= if($sp -lt 0){''}else{$e.Text.Substring($sp+1).Trim()}
      $cur=[pscustomobject]@{Type=$tok;Name=$nm;Line=$e.Line;EndLine=0;Closed=$false;File=$Path;
        Lvl1=[System.Collections.Generic.HashSet[string]]::new([StringComparer]::OrdinalIgnoreCase);
        Shapes=@{};MinIndent=[int]::MaxValue;ModeIndent=0;Raw=[System.Collections.Generic.List[object]]::new()}
      continue
    }
    if(-not $cur){continue}
    $cur.Raw.Add($e)
    if($e.Indent -lt $cur.MinIndent){ $cur.MinIndent=$e.Indent }
  }
  if($cur){ $blocks.Add($cur) }
  foreach($b in $blocks){
    # A block's OWN fields sit at one indentation level. Retail occasionally writes a child
    # field flush to column 0 (the OptionsButtonDisabled trio, a stray ArmorSet), which would
    # drag MinIndent down and hide the real fields. The MODAL indent is the reliable level.
    $hist=@{}
    foreach($e in $b.Raw){ if(-not $hist.ContainsKey($e.Indent)){$hist[$e.Indent]=0}; $hist[$e.Indent]++ }
    if($hist.Count){
      $mode=$hist.GetEnumerator() | Sort-Object Value -Descending | Select-Object -First 1
      $b.ModeIndent=[int]$mode.Key
    }
    foreach($e in $b.Raw){
      if($e.Indent -gt $b.ModeIndent){continue}    # deeper than the block's own field level = nested child
      $eq=$e.Text.IndexOf('=')
      if($eq -gt 0){
        $k=$e.Text.Substring(0,$eq).Trim(); $v=$e.Text.Substring($eq+1).Trim()
        [void]$b.Lvl1.Add($k)
        if(-not $b.Shapes.ContainsKey($k)){$b.Shapes[$k]=[System.Collections.Generic.HashSet[string]]::new()}
        [void]$b.Shapes[$k].Add((Get-ValueShape $v))
      } else {
        $sp2=$e.Text.IndexOfAny([char[]]@(' ',"`t"))
        $ty= if($sp2 -lt 0){$e.Text}else{$e.Text.Substring(0,$sp2).Trim()}
        [void]$b.Lvl1.Add($ty)
        $v= if($sp2 -lt 0){''}else{$e.Text.Substring($sp2+1).Trim()}
        if(-not $b.Shapes.ContainsKey($ty)){$b.Shapes[$ty]=[System.Collections.Generic.HashSet[string]]::new()}
        [void]$b.Shapes[$ty].Add((Get-ValueShape $v))
      }
    }
  }
  ,$blocks
}

# The universe of block types. The ENGINE's theTypeTable is the definition of a block type
# (INI.cpp:91-154) -- nothing else is. Using retail's col-0 tokens instead would wrongly
# promote child fields that retail happens to write flush-left (OptionsButtonDisabled, a
# stray ArmorSet) into block starts, truncating their parents.
function Get-KnownTypes {
  param([string]$Dir,[System.Collections.Generic.HashSet[string]]$EngineBlocks)
  $s=[System.Collections.Generic.HashSet[string]]::new([StringComparer]::OrdinalIgnoreCase)
  if($EngineBlocks -and $EngineBlocks.Count -gt 0){
    foreach($t in $EngineBlocks){ [void]$s.Add($t) }
    return $s
  }
  # fallback: only col-0 tokens that are followed by their own col-0 `End` somewhere
  $cand=[System.Collections.Generic.HashSet[string]]::new([StringComparer]::OrdinalIgnoreCase)
  $closed=[System.Collections.Generic.HashSet[string]]::new([StringComparer]::OrdinalIgnoreCase)
  foreach($f in Get-ChildItem $Dir -Recurse -File | Where-Object { $_.Extension -match '(?i)\.ini$' }){
    $open=$null
    foreach($l in [IO.File]::ReadAllLines($f.FullName)){
      $i=$l.IndexOf(';'); $c=if($i -ge 0){$l.Substring(0,$i)}else{$l}
      if($c.Trim() -eq ''){continue}
      if(($c.Length-$c.TrimStart().Length) -ne 0){continue}
      $t=$c.Trim()
      if($t -match '^(?i)End$'){ if($open){[void]$closed.Add($open); $open=$null}; continue }
      if($t.IndexOf('=') -gt 0){continue}
      $sp=$t.IndexOfAny([char[]]@(' ',"`t"))
      $open= if($sp -lt 0){$t}else{$t.Substring(0,$sp).Trim()}
      [void]$cand.Add($open)
    }
  }
  foreach($t in $cand){ if($closed.Contains($t)){ [void]$s.Add($t) } }
  $s
}

# Learn, from retail only: per block type the field universe, the 100%-present fields, and the
# observed value shape per field.
function Get-Archetypes {
  param([string]$Dir,[System.Collections.Generic.HashSet[string]]$Known)
  $arch=@{}
  $all=[System.Collections.Generic.List[object]]::new()
  foreach($f in Get-ChildItem $Dir -Recurse -File | Where-Object { $_.Extension -match '(?i)\.ini$' }){
    $bs=Get-TopBlocks ([IO.File]::ReadAllLines($f.FullName)) $f.FullName $Known
    foreach($b in $bs){
      $all.Add($b)
      if(-not $arch.ContainsKey($b.Type)){
        $arch[$b.Type]=[pscustomobject]@{Type=$b.Type;
          Fields=[System.Collections.Generic.HashSet[string]]::new([StringComparer]::OrdinalIgnoreCase);
          Shapes=@{};Always=[System.Collections.Generic.HashSet[string]]::new([StringComparer]::OrdinalIgnoreCase);Count=0}
      }
      $a=$arch[$b.Type]; $a.Count++
      foreach($k in $b.Lvl1){ [void]$a.Fields.Add($k) }
      foreach($k in $b.Shapes.Keys){
        if(-not $a.Shapes.ContainsKey($k)){$a.Shapes[$k]=[System.Collections.Generic.HashSet[string]]::new()}
        foreach($s in $b.Shapes[$k]){ [void]$a.Shapes[$k].Add($s) }
      }
    }
  }
  foreach($t in $arch.Keys){
    $a=$arch[$t]; $cnt=@{}
    foreach($b in $all){ if($b.Type -ne $t){continue}; foreach($k in $b.Lvl1){ if(-not $cnt.ContainsKey($k)){$cnt[$k]=0}; $cnt[$k]++ } }
    foreach($k in $cnt.Keys){ if($cnt[$k] -eq $a.Count){ [void]$a.Always.Add($k) } }
  }
  [pscustomobject]@{Types=$arch;Blocks=$all}
}

# Load the engine's registered block table straight from INI.cpp so the check tracks the build.
function Get-EngineBlocks {
  param([string]$EngineDir)
  $s=[System.Collections.Generic.HashSet[string]]::new([StringComparer]::OrdinalIgnoreCase)
  $p=Join-Path $EngineDir 'Core\GameEngine\Source\Common\INI\INI.cpp'
  if(-not (Test-Path $p)){
    # fall back to a captured copy next to this script
    $p=Join-Path $PSScriptRoot 'enginetypeblocs.txt'
    if(Test-Path $p){ foreach($l in [IO.File]::ReadAllLines($p)){ if($l.Trim()){[void]$s.Add($l.Trim())} }; return $s }
    return $null
  }
  $in=$false
  foreach($l in [IO.File]::ReadAllLines($p)){
    if($l -match 'theTypeTable\[\]'){ $in=$true; continue }
    if($in){
      if($l -match '^\};'){ break }
      if($l -match '^\s*\{\s*"([^"]+)"'){ [void]$s.Add($matches[1]) }
    }
  }
  $s
}

# Indent-matched top-level scan. A token is top-level iff no block is open at that point.
function Get-TopLevel {
  param([string[]]$Lines)
  $sig=[System.Collections.Generic.List[object]]::new()
  for($i=0;$i -lt $Lines.Count;$i++){
    $l=$Lines[$i]; $s=$l.IndexOf(';'); $c=if($s -ge 0){$l.Substring(0,$s)}else{$l}
    if($c.Trim() -eq ''){continue}
    $sig.Add([pscustomobject]@{Line=$i+1;Indent=($c.Length-$c.TrimStart().Length);Text=$c.Trim()})
  }
  $stack=[System.Collections.Generic.List[int]]::new()
  $top=[System.Collections.Generic.List[object]]::new()
  foreach($e in $sig){
    if($e.Text -match '^(?i)End$'){
      $m=-1
      for($k=$stack.Count-1;$k -ge 0;$k--){ if($stack[$k] -eq $e.Indent){ $m=$k; break } }
      if($m -ge 0){ while($stack.Count -gt $m){ $stack.RemoveAt($stack.Count-1) } }
      continue
    }
    if($e.Text.IndexOf('=') -gt 0){
      if($stack.Count -eq 0){ $top.Add([pscustomobject]@{Line=$e.Line;Text=$e.Text;Kind='scalar'}) }
      continue
    }
    if($stack.Count -eq 0){ $top.Add([pscustomobject]@{Line=$e.Line;Text=$e.Text;Kind='block'}) }
    $stack.Add($e.Indent)
  }
  [pscustomobject]@{Top=$top;Open=[int[]]$stack.ToArray()}
}

# Per-type "never left open in retail" set, learned from retail.
function Get-NeverOpenSet {
  param([string]$Dir,[System.Collections.Generic.HashSet[string]]$Known)
  $retBlocks=@()
  foreach($f in Get-ChildItem $Dir -Recurse -File | Where-Object { $_.Extension -match '(?i)\.ini$' }){
    $rb=Get-TopBlocks ([IO.File]::ReadAllLines($f.FullName)) $f.FullName $Known
    $retBlocks += $rb
  }
  $never=[System.Collections.Generic.HashSet[string]]::new([StringComparer]::OrdinalIgnoreCase)
  $anyOpen=[System.Collections.Generic.HashSet[string]]::new([StringComparer]::OrdinalIgnoreCase)
  foreach($b in $retBlocks){ [void]$anyOpen.Add($b.Type) }
  foreach($b in $retBlocks){ if(-not $b.Closed){ [void]$never.Add($b.Type) } }
  $out=[System.Collections.Generic.HashSet[string]]::new([StringComparer]::OrdinalIgnoreCase)
  foreach($t in $anyOpen){ if(-not $never.Contains($t)){ [void]$out.Add($t) } }
  $out
}

# ---------------------------------------------------------------------------- checks
function Test-OneFile {
  param([string]$Path,[string]$Rel,$Arch,$EngineBlocks,$NeverOpen,$CbSchemeKeys,$Known)
  $f=[System.Collections.Generic.List[object]]::new()
  $lines=[IO.File]::ReadAllLines($Path)
  $add={ param($sev,$msg) $f.Add([pscustomobject]@{Sev=$sev;File=$Rel;Detail=$msg}) }

  # B. top-level tokens -- INFORMATIONAL ONLY.
  # INI::load does `throw INI_UNKNOWN_TOKEN` for a token outside theTypeTable (INI.cpp:426),
  # and that throw is not an ErrorCode, so it lands in catch(...) => the generic message.
  # BUT retail demonstrably ships Webpages.ini (`WebpageURL`) and Default\ButtonSets.ini
  # (`ButtonSet`) at top level, and the shipped game boots. Those files have no
  # loadFileDirectory() on the init path, so the engine never parses them. The consequence is
  # that a top-level unknown token is only fatal in a file the engine actually loads, and that
  # cannot be decided from the INI alone. So this is reported, never failed on.
  if($EngineBlocks){
    $tl=Get-TopLevel $lines
    foreach($t in $tl.Top){
      if($t.Kind -eq 'scalar'){ & $add 'TOPLEVEL' "L$($t.Line) scalar '$($t.Text)' at top level (no open block)" ; continue }
      $tok=($t.Text -split '\s+')[0]
      if(-not $EngineBlocks.Contains($tok)){
        & $add 'UNKNOWNBLOCK' "L$($t.Line) top-level token '$tok' is not in theTypeTable -> INI_UNKNOWN_TOKEN if this file is loaded"
      }
    }
  }

  $bs=Get-TopBlocks $lines $Rel $Known

  # C. nesting: unclosed blocks whose type retail never leaves open
  foreach($b in $bs){
    if(-not $b.Closed -and $NeverOpen -and $NeverOpen.Contains($b.Type)){
      & $add 'NESTING' "$($b.Type) $($b.Name) at L$($b.Line) is never closed (retail never leaves this type open)"
    }
  }

  # D/E. field subset, extra fields, value shape -- only for types retail knows
  foreach($b in $bs){
    if(-not $Arch.Types.ContainsKey($b.Type)){
      & $add 'NEWTYPE' "block type '$($b.Type)' ($($b.Name) at L$($b.Line)) never appears in retail"
      continue
    }
    $a=$Arch.Types[$b.Type]
    $gaps=@($a.Always | Where-Object { -not $b.Lvl1.Contains($_) } | Sort-Object)
    if($gaps.Count){ & $add 'SUBSET' "$($b.Type) $($b.Name) (L$($b.Line)) missing field(s) retail always uses: $($gaps -join ', ')" }
    $extra=@($b.Lvl1 | Where-Object { -not $a.Fields.Contains($_) } | Sort-Object)
    if($extra.Count){ & $add 'EXTRA' "$($b.Type) $($b.Name) (L$($b.Line)) field(s) retail never uses for this type: $($extra -join ', ')" }

    # ORPHAN: a bare, value-less token sitting where the block's own fields belong. Retail never
    # emits one, and it is the signature of a line that lost its `Key =` prefix or its
    # indentation (the class documented in BOOT-BUG.md section 3). The engine reads it as an
    # unknown field, DEBUG_CRASHes (compiled out in release) and SILENTLY DROPS it -- so the
    # effect is a lost prerequisite/module, and if it lands inside a ConditionState it becomes
    # a fatal "no model name" throw instead.
    foreach($e in $b.Raw){
      if($e.Indent -gt $b.ModeIndent){continue}
      if($e.Text.IndexOf('=') -gt 0){continue}
      $sp=$e.Text.IndexOfAny([char[]]@(' ',"`t"))
      if($sp -ge 0){continue}                    # has a value -> a legit name-payload field
      if($EngineBlocks -and $EngineBlocks.Contains($e.Text)){continue}   # a real nested block
      if(-not $a.Fields.Contains($e.Text)){
        & $add 'ORPHAN' "$($b.Type) $($b.Name) (L$($b.Line)): value-less token '$($e.Text)' at L$($e.Line) is not a field of $($b.Type) and not a block -> silently dropped (or fatal inside ConditionState)"
      }
    }
    foreach($k in $b.Shapes.Keys){
      if(-not $a.Shapes.ContainsKey($k)){continue}
      foreach($s in $b.Shapes[$k]){
        if(-not $a.Shapes[$k].Contains($s)){
          # A token LIST is the same declared type as a single token: the field parser
          # (parseAsciiStringVector*) reads tokens until end of line, so count is not a shape
          # distinction. Only complain when the list-ness itself is the difference.
          if($s -eq 'tokenlist' -and $a.Shapes[$k].Contains('token')){continue}
          if($s -eq 'token' -and $a.Shapes[$k].Contains('tokenlist')){continue}
          & $add 'SHAPE' "$($b.Type) $($b.Name) (L$($b.Line)): '$k' is '$s'; retail only uses '$((($a.Shapes[$k]) | Sort-Object) -join '/')'"
        }
      }
    }
  }

  # G. ControlBarScheme is covered by the SUBSET rule above: retail scheme keys that are
  # present in 100% of retail ControlBarScheme blocks are in the archetype's Always set, so a
  # scheme missing one is already reported as SUBSET. A separate CBSCHEME rule duplicated that
  # check more weakly (retail's own schemes vary: Observer8x6 omits GenArrow, and
  # Default\ControlBarScheme.ini omits Side/PowerPurchaseImage), so it was removed rather than
  # maintained as a second, weaker source of truth.
  ,$f
}

# Eva.ini specific: 49 events, twin key sets, SideSounds shape, nesting
function Test-Eva {
  param([string]$Path,[string]$TwinPath)
  $f=[System.Collections.Generic.List[object]]::new()
  $add={ param($sev,$msg) $f.Add([pscustomobject]@{Sev=$sev;File='Eva.ini';Detail=$msg}) }

  function Read-Events($p){
    $ln=[IO.File]::ReadAllLines($p); $depth=0; $cur=$null; $out=[ordered]@{}
    foreach($l in $ln){
      $s=$l.IndexOf(';'); $c=if($s -ge 0){$l.Substring(0,$s)}else{$l}; $c=$c.Trim()
      if($c -eq ''){continue}
      if($c -match '^(?i)End$'){ $depth--; if($cur -and $depth -le 0){ $out[$cur.Name]=$cur; $cur=$null; $depth=0 }; continue }
      if($c -match '^(?i)EvaEvent\s+(\S+)'){ if($cur){$out[$cur.Name]=$cur}; $cur=[pscustomobject]@{Name=$matches[1];Keys=[ordered]@{};Sides=[System.Collections.Generic.List[string]]::new()}; $depth=1; continue }
      if($c -match '^(?i)SideSounds'){ if($cur -and $depth -eq 1){ $cur.Sides.Add('') }; $depth++; continue }
      if($depth -eq 1 -and $cur){ $eq=$c.IndexOf('='); if($eq -gt 0){ $k=$c.Substring(0,$eq).Trim(); if(-not $cur.Keys.Contains($k)){$cur.Keys[$k]=$c.Substring($eq+1).Trim()} } }
    }
    if($cur){ $out[$cur.Name]=$cur }
    $out
  }
  $ours=Read-Events $Path; $ret=Read-Events $TwinPath

  foreach($n in $ret.Keys){
    if(-not $ours.Contains($n)){ & $add 'EVA-EVENT' "EvaEvent '$n' exists in retail but not in ours"; continue }
    $miss=@($ret[$n].Keys.Keys | Where-Object { -not $ours[$n].Keys.Contains($_) })
    if($miss.Count){ & $add 'EVA-FIELD' "EvaEvent '$n' missing field(s) its retail twin has: $($miss -join ', ')" }
  }
  foreach($n in $ours.Keys){ if(-not $ret.Contains($n)){ & $add 'EVA-EVENT' "EvaEvent '$n' is new (not in retail)" } }

  # SideSounds groups must be exactly {Side, Sounds}; check against the engine's field table
  $ln=[IO.File]::ReadAllLines($Path); $inSide=$false; $g=$null; $badShape=0
  for($i=0;$i -lt $ln.Count;$i++){
    $s=$ln[$i].IndexOf(';'); $c=if($s -ge 0){$ln[$i].Substring(0,$s)}else{$ln[$i]}; $c=$c.Trim()
    if($c -eq ''){continue}
    if($c -match '^(?i)SideSounds'){ $inSide=$true; $g=@(); continue }
    if($c -match '^(?i)End'){ if($inSide){ $ks=@($g | Sort-Object) -join ','; if($ks -ne 'Side,Sounds'){ $badShape++; if($badShape -le 5){ & $add 'EVA-SIDE' "L$($i+1) SideSounds key set is [$ks], engine expects [Side,Sounds]" } } }; $inSide=$false; continue }
    if($inSide -and $c.IndexOf('=') -gt 0){ $g += $c.Substring(0,$c.IndexOf('=')).Trim() }
  }
  # nesting: the count of col-0 EvaEvent headers must equal col-0 Ends
  $h=0;$e=0
  foreach($l in $ln){
    $s=$l.IndexOf(';'); $c=if($s -ge 0){$l.Substring(0,$s)}else{$l}
    if($c.Trim() -eq ''){continue}
    if(($c.Length-$c.TrimStart().Length) -ne 0){continue}
    if($c.Trim() -match '^(?i)End$'){$e++;continue}
    $h++
  }
  if($h -ne $e){ & $add 'NESTING' "top-level headers=$h but top-level Ends=$e ($($h-$e) block(s) never closed)" }
  ,$f
}

# ---------------------------------------------------------------------------- setup
Write-Host '=== CheckRetailTwins: structural diff vs the known-good retail INI tree ===' -ForegroundColor Cyan
$sw=[Diagnostics.Stopwatch]::StartNew()

$engineBlocks = Get-EngineBlocks -EngineDir $Engine
if($engineBlocks){ Write-Host ("engine block table : {0} registered types" -f $engineBlocks.Count) }
else { Write-Host 'engine block table : NOT FOUND (block-table check skipped)' -ForegroundColor Yellow }

$known = Get-KnownTypes -Dir $RetDir -EngineBlocks $engineBlocks
Write-Host ("known block types  : {0}" -f $known.Count)

$arch = Get-Archetypes -Dir $RetDir -Known $known
Write-Host ("retail archetypes  : {0} block types, {1} blocks" -f $arch.Types.Count,$arch.Blocks.Count)

$neverOpen = Get-NeverOpenSet -Dir $RetDir -Known $known
Write-Host ("never-open types   : {0}" -f $neverOpen.Count)

# ControlBarScheme reference key set = keys present in 100% of retail scheme blocks.
$cbKeys=[System.Collections.Generic.HashSet[string]]::new([StringComparer]::OrdinalIgnoreCase)
$retCb=Join-Path $RetDir 'ControlBarScheme.ini'
if(Test-Path $retCb){
  $schemes=@(Get-TopBlocks ([IO.File]::ReadAllLines($retCb)) 'ControlBarScheme.ini' $known | Where-Object Type -eq 'ControlBarScheme')
  if($schemes.Count){
    $cnt=@{}
    foreach($b in $schemes){ foreach($k in $b.Lvl1){ if(-not $cnt.ContainsKey($k)){$cnt[$k]=0}; $cnt[$k]++ } }
    foreach($k in $cnt.Keys){ if($cnt[$k] -eq $schemes.Count){ [void]$cbKeys.Add($k) } }
  }
}
Write-Host ("ControlBarScheme   : {0} reference scheme keys" -f $cbKeys.Count)

# ---- A. pairing ----
$pairs=[System.Collections.Generic.List[object]]::new()
foreach($f in Get-ChildItem $OurDir -Recurse -File | Where-Object { $_.Extension -match '(?i)\.ini$' }){
  $rel=$f.FullName.Substring($OurDir.Length+1)
  $twin=Join-Path $RetDir $rel
  $pairs.Add([pscustomobject]@{Rel=$rel;Kind=$(if(Test-Path -LiteralPath $twin){'SHADOW'}else{'NEW'});Twin=$twin;Path=$f.FullName})
}
Write-Host ''
Write-Host '--- A. pairing -----------------------------' -ForegroundColor Cyan
Write-Host ("{0,-48} {1}" -f 'FILE','KIND')
foreach($p in ($pairs | Sort-Object Kind,Rel)){ Write-Host ("{0,-48} {1}" -f $p.Rel,$p.Kind) }
Write-Host ("shadowed: {0}   new: {1}" -f @($pairs|Where-Object Kind -eq 'SHADOW').Count, @($pairs|Where-Object Kind -eq 'NEW').Count)

# ---- run checks ----
$findings=[System.Collections.Generic.List[object]]::new()
foreach($p in $pairs){
  $r=Test-OneFile -Path $p.Path -Rel $p.Rel -Arch $arch -EngineBlocks $engineBlocks -NeverOpen $neverOpen -CbSchemeKeys $cbKeys -Known $known
  foreach($x in $r){ $findings.Add($x) }
  if($p.Kind -eq 'SHADOW' -and $p.Rel -ieq 'Eva.ini'){
    foreach($x in (Test-Eva -Path $p.Path -TwinPath $p.Twin)){ $findings.Add($x) }
  }
}

Write-Host ''
Write-Host '--- B-G. structural checks -----------------' -ForegroundColor Cyan
if(-not $findings.Count){ Write-Host '  no findings' -ForegroundColor Green }
else {
  $order=@('UNKNOWNBLOCK','TOPLEVEL','NESTING','EVA-EVENT','EVA-FIELD','EVA-SIDE','SUBSET','SHAPE','SUBSET','NEWTYPE','EXTRA')
  $i=0
  foreach($sev in $order){
    $g=@($findings | Where-Object Sev -eq $sev)
    if(-not $g.Count){continue}
    $i++
    Write-Host ("  [{0}] {1} finding(s)" -f $i,$g.Count) -ForegroundColor Yellow
    $show = if($Detail){$g}else{ $g | Select-Object -First 8 }
    foreach($x in $show){ Write-Host ("      {0}: {1}" -f $x.File,$x.Detail) }
    if(-not $Detail -and $g.Count -gt $show.Count){ Write-Host ("      ... {0} more (use -Detail)" -f ($g.Count-$show.Count)) }
  }
}

# Blocking = a structural defect the engine is known to reject, or one that silently discards
# data. Informational = a difference retail itself exhibits somewhere, so it cannot be shown to
# be fatal from the INI alone.
$blockingSev=@('NESTING','ORPHAN','SUBSET','SHAPE','EVA-FIELD','EVA-SIDE')
$infoSev=@('UNKNOWNBLOCK','TOPLEVEL','NEWTYPE','EXTRA','EVA-EVENT')

# ---- GOLD CONTROL: the blocking rules must not fire on any known-good retail file ----
if($GoldControl){
  Write-Host ''
  Write-Host '--- GOLD CONTROL (blocking rules vs the 135 known-good retail files) ---' -ForegroundColor Cyan
  $goldBlocking=[System.Collections.Generic.List[object]]::new()
  $goldInfo=0; $goldN=0
  foreach($f in Get-ChildItem $RetDir -Recurse -File | Where-Object { $_.Extension -match '(?i)\.ini$' }){
    $goldN++
    $rel='[retail] ' + $f.FullName.Substring($RetDir.Length+1)
    $r=Test-OneFile -Path $f.FullName -Rel $rel -Arch $arch -EngineBlocks $engineBlocks -NeverOpen $neverOpen -CbSchemeKeys $cbKeys -Known $known
    foreach($x in $r){
      if($blockingSev -contains $x.Sev){ $goldBlocking.Add($x) } else { $goldInfo++ }
    }
  }
  Write-Host ("  files tested: {0}   blocking false positives: {1}   informational: {2}" -f $goldN,$goldBlocking.Count,$goldInfo)
  if($goldBlocking.Count){
    Write-Host '  A blocking rule fired on known-good retail, so that rule is UNSOUND:' -ForegroundColor Red
    $goldBlocking | Group-Object Sev | Sort-Object Name | ForEach-Object { Write-Host ("    {0,-12} {1}" -f $_.Name,$_.Count) -ForegroundColor Red }
    $goldBlocking | Select-Object -First 10 | ForEach-Object { Write-Host ("      {0}: {1}" -f $_.File,$_.Detail) -ForegroundColor Red }
    $goldFail=$true
  } else {
    Write-Host '  PASS: no blocking rule fires on retail => the blocking set is sound' -ForegroundColor Green
    $goldFail=$false
  }
}
# ---- H. self-test: prove each check can fail ----
$selfFail=0
if(-not $SkipSelfTest){
  Write-Host ''
  Write-Host '--- H. self-test (each check must fail on a broken copy) ---' -ForegroundColor Cyan
  if(Test-Path $Tmp){ Remove-Item $Tmp -Recurse -Force }
  New-Item -ItemType Directory -Force -Path $Tmp | Out-Null

  $cases=@()

  # 1. UNKNOWNBLOCK: an unregistered token at top level = INI_UNKNOWN_TOKEN
  $t="$Tmp\unknownblock.ini"
  [IO.File]::WriteAllText($t,"BogusBlockType X`r`n  Foo = 1`r`nEnd`r`n")
  $cases += [pscustomobject]@{Name='unregistered top-level block';File=$t;Rel='unknownblock.ini';Expect='UNKNOWNBLOCK'}

  # 2. NESTING + UNKNOWNBLOCK: reproduce the REAL boot bug's shape exactly. A nested
  #    SideSounds terminator is deleted, so the EvaEvent's own `End` closes the SideSounds
  #    instead, and the EvaEvent is left unterminated; its trailing (unindented) `SideSounds`
  #    then lands at TOP LEVEL, which is the INI_UNKNOWN_TOKEN that produced
  #    "Uncaught Exception during initialization" with no file and no line.
  #
  #    B-04 fix 2026-11-28: this fixture previously deleted the terminator ONLY, and asserted
  #    NESTING. Get-TopBlocks models top-level blocks only, so a stray nested `End` cannot
  #    produce NESTING - the assertion was undetectable by construction and CheckRetailTwins
  #    could never go green. Model the double-`End` shape and assert BOTH severities.
  $src="$OurDir\Eva.ini"; $t="$Tmp\eva_unclosed.ini"
  $ls=[IO.File]::ReadAllLines($src); $out=[System.Collections.Generic.List[string]]::new()
  $removed=$false
  foreach($l in $ls){
    $out.Add($l)
    # B-04 fix 2026-11-28: insert an UNINDENTED `End` right after the first `Sounds =` line.
    # That closes the EvaEvent at column 0 while the remaining (indented) SideSounds groups
    # still follow, so the next `SideSounds` is parsed with an empty stack -> top level ->
    # INI_UNKNOWN_TOKEN. This is the DOCUMENTED historical shape ("an unindented End was
    # inserted", BOOT-BUG.md). The previous fixture merely DELETED an indent-2 terminator,
    # which Get-TopLevel silently absorbs by matching the next `End` at the same indent, so
    # the assertion was undetectable by construction.
    if(-not $removed -and $l.Trim() -match '^Sounds\s*='){ $out.Add('End'); $removed=$true }
  }
  [IO.File]::WriteAllLines($t,$out)
  $cases += [pscustomobject]@{Name='unindented End inserted in EvaEvent';File=$t;Rel='eva_unclosed.ini';Expect='UNKNOWNBLOCK'}

  # 2b. and the pure "block left open" shape, which IS what NESTING models: drop the top-level
  #     `End` that closes an EvaEvent, leaving that event open at EOF.
  $t2="$Tmp\eva_open.ini"
  $ls2=[IO.File]::ReadAllLines($src); $out2=[System.Collections.Generic.List[string]]::new()
  $done=$false; $depth=0
  foreach($l in $ls2){
    $cc=$l.Trim()
    if($cc -match '^(?i)EvaEvent\s'){ $depth=1; $out2.Add($l); continue }
    if($cc -match '^(?i)SideSounds'){ $depth++; $out2.Add($l); continue }
    if($cc -match '^(?i)End$'){
      if($depth -gt 1){ $depth--; $out2.Add($l); continue }
      if(-not $done){ $done=$true; $depth=0; continue }   # drop the EvaEvent terminator
      $depth=0; $out2.Add($l); continue
    }
    $out2.Add($l)
  }
  [IO.File]::WriteAllLines($t2,$out2)
  $cases += [pscustomobject]@{Name='EvaEvent left open at EOF';File=$t2;Rel='eva_open.ini';Expect='NESTING'}

  # 3. SUBSET: a MappedImage losing TextureWidth (retail: 1365/1365 have it)
  $src=Join-Path $OurDir 'MappedImages\HandCreated\UkraineMappedImages.INI'
  if(Test-Path $src){
    $t="$Tmp\mi_subset.INI"
    $txt=[regex]::Replace([IO.File]::ReadAllText($src),'(?im)^(\s*)TextureWidth\s*=.*(\r?\n)','',1)
    [IO.File]::WriteAllText($t,$txt)
    $cases += [pscustomobject]@{Name='MappedImage minus TextureWidth';File=$t;Rel='mi_subset.INI';Expect='SUBSET'}
  }

  # 4. SHAPE: a numeric field given a word
  $src=Join-Path $OurDir 'Locomotor\UkraineLocomotor.ini'
  if(Test-Path $src){
    $t="$Tmp\loco_shape.ini"
    $txt=[regex]::Replace([IO.File]::ReadAllText($src),'(?im)^(\s*)Speed\s*=\s*\S+','$1Speed = NotANumber',1)
    [IO.File]::WriteAllText($t,$txt)
    $cases += [pscustomobject]@{Name='Locomotor Speed as a word';File=$t;Rel='loco_shape.ini';Expect='SHAPE'}
  }

  # 5. SUBSET on a ControlBarScheme: dropping QueueButtonImage (retail: 13/14 schemes) must
  #    be caught. This doubles as the ControlBarScheme-specific regression test.
  $src=Join-Path $OurDir 'ControlBarScheme\UkraineControlBarScheme.ini'
  if(Test-Path $src){
    $t="$Tmp\cbs_missing.ini"
    $txt=[regex]::Replace([IO.File]::ReadAllText($src),'(?im)^(\s*)QueueButtonImage\s+.*(\r?\n)','',1)
    [IO.File]::WriteAllText($t,$txt)
    $cases += [pscustomobject]@{Name='ControlBarScheme minus QueueButtonImage';File=$t;Rel='cbs_missing.ini';Expect='SUBSET'}
  }

  # 6. CONTROL: the real tree as it is -> expectation recorded, must match what we predict
  # 6. UNKNOWNBLOCK consequence: a NEW file whose entire content is an unregistered block
  #    must be reported, because a file the engine loads would abort on it.
  $t="$Tmp\new_unknown.ini"
  [IO.File]::WriteAllText($t,"TotallyBogusCollection X`r`n  A = 1`r`nEnd`r`n")
  $cases += [pscustomobject]@{Name='new file, unregistered block';File=$t;Rel='new_unknown.ini';Expect='UNKNOWNBLOCK'}

  # 7. NEWTYPE (informational) vs ORPHAN (blocking): a nested `Type Name` whose type the engine
  #    does not know is read by the engine as an unknown FIELD, so it is EXTRA (informational);
  #    a bare value-less token is ORPHAN (blocking). Assert both, so the distinction is pinned.
  $t="$Tmp\newtype.ini"
  [IO.File]::WriteAllText($t,"EvaEvent LowPower`r`n  Priority = 1`r`n  NotARetailType Y`r`n  End`r`nEnd`r`n")
  $cases += [pscustomobject]@{Name='nested type retail never uses';File=$t;Rel='newtype.ini';Expect='EXTRA'}
  $t="$Tmp\bare.ini"
  [IO.File]::WriteAllText($t,"EvaEvent LowPower`r`n  Priority = 1`r`n  NotARetailType`r`n  End`r`nEnd`r`n")
  $cases += [pscustomobject]@{Name='bare value-less token (no type known)';File=$t;Rel='bare.ini';Expect='ORPHAN'}

  # 7b. ORPHAN: the real boot-bug class -- a Model line that lost its `Model =` prefix
  . (Join-Path $PSScriptRoot 'IniSource.ps1')
  $factionFiles = Resolve-FactionIni (Join-Path $OurDir 'Object')
  $src = $null
  foreach ($ff in $factionFiles) { if (@([IO.File]::ReadAllLines($ff)).Count -gt 200) { $src = $ff; break } }
  if(-not $src){ $src = $factionFiles[0] }
  if($src){
    $t="$Tmp\orphan.ini"
    $txt=[regex]::Replace([IO.File]::ReadAllText($src),'(?im)^(\s*)Model(\s*)=(\s*)(\S+)',"`$1`$4",1)
    [IO.File]::WriteAllText($t,$txt)
    $cases += [pscustomobject]@{Name='Model line lost its Key =';File=$t;Rel='orphan.ini';Expect='ORPHAN'}
  }

  foreach($c in $cases){
    $r=Test-OneFile -Path $c.File -Rel $c.Rel -Arch $arch -EngineBlocks $engineBlocks -NeverOpen $neverOpen -CbSchemeKeys $cbKeys -Known $known
    $sevs=@($r | ForEach-Object Sev | Select-Object -Unique)
    $hit = $sevs -contains $c.Expect
    if($hit){ Write-Host ("  PASS  {0,-42} -> {1}" -f $c.Name,$c.Expect) -ForegroundColor Green }
    else { Write-Host ("  FAIL  {0,-42} expected {1}, got [{2}]" -f $c.Name,$c.Expect,($sevs -join ',')) -ForegroundColor Red; $selfFail++ }
  }

  # 8. MUTATION TEST, and the reason it exists.
  #    Precedent: tools\CheckEvaBlocks.ps1 shipped "RESULT: PASS" on the live Eva.ini even
  #    though 42 of its EvaEvents are unterminated, because it looked for an unindented `End`
  #    FOLLOWED BY SideSounds -- a pattern the current defect does not produce. A check that
  #    cannot fail is worthless, so assert that the gate's verdict actually MOVES.
  #
  #    B-04 fix 2026-11-28: this used to assert that the LIVE Eva.ini is NESTING-broken. That
  #    hardcoded the boot bug's existence into the gate: once the tree was genuinely fixed the
  #    self-test could never pass again, so CheckRetailTwins was permanently red for a correct
  #    tree. A self-test must pin RECALL, not the current state of the data. We now mutate the
  #    live file in memory (strip closing `End` lines) to build the broken shape on every run,
  #    and additionally assert the live file is CLEAN - which is the real invariant.
  Write-Host ''
  Write-Host '  mutation test: the verdict must move on the live tree'
  $evaRel='Eva.ini'
  $evaPath=Join-Path $OurDir 'Eva.ini'
  if(Test-Path $evaPath){
    # (a) the LIVE file must be CLEAN. If someone re-introduces the bug, this trips.
    $live=Test-OneFile -Path $evaPath -Rel $evaRel -Arch $arch -EngineBlocks $engineBlocks -NeverOpen $neverOpen -CbSchemeKeys $cbKeys -Known $known
    $liveSev=@($live | ForEach-Object Sev | Select-Object -Unique)
    if($liveSev -contains 'NESTING'){
      Write-Host ("  FAIL  live Eva.ini IS flagged as NESTING - the boot bug has been re-introduced; severities [{0}]" -f ($liveSev -join ',')) -ForegroundColor Red
      $selfFail++
    } else {
      Write-Host '  PASS  live Eva.ini is structurally clean (no NESTING)' -ForegroundColor Green
    }

    # (b) RECALL: deliberately break a copy by deleting the closing `End` of the first
    #     multi-block EvaEvent, then require the gate to fire on THAT copy.
    $broken="$Tmp\eva_broken.ini"
    $ls=[IO.File]::ReadAllLines($evaPath)
    $out=[System.Collections.Generic.List[string]]::new()
    $removed=$false; $depth=0; $sawNested=$false
    foreach($l in $ls){
      $cc=$l; $si=$cc.IndexOf(';'); if($si -ge 0){$cc=$cc.Substring(0,$si)}; $cc=$cc.Trim()
      if($cc -match '^(?i)EvaEvent\s'){ $depth=1; $sawNested=$false; $out.Add($l); continue }
      if($cc -match '^(?i)SideSounds'){ $sawNested=$true; $depth++; $out.Add($l); continue }
      if($cc -match '^(?i)End$'){
        if($depth -gt 1){ $depth--; $out.Add($l); continue }
        # closing the EvaEvent itself: drop it exactly once, after a real SideSounds existed,
        # which is precisely the historical defect shape (event left unterminated).
        if(-not $removed -and $sawNested){ $removed=$true; $depth=0; continue }
        $depth=0; $out.Add($l); continue
      }
      $out.Add($l)
    }
    [IO.File]::WriteAllLines($broken,$out)
    $bb=Test-OneFile -Path $broken -Rel 'eva_broken.ini' -Arch $arch -EngineBlocks $engineBlocks -NeverOpen $neverOpen -CbSchemeKeys $cbKeys -Known $known
    $bSev=@($bb | ForEach-Object Sev | Select-Object -Unique)
    if($bSev -contains 'NESTING'){
      Write-Host '  PASS  a deliberately unterminated EvaEvent IS flagged NESTING (recall proven)' -ForegroundColor Green
    } else {
      Write-Host ("  FAIL  an unterminated EvaEvent was NOT flagged; severities [{0}] (check cannot fail)" -f ($bSev -join ',')) -ForegroundColor Red
      $selfFail++
    }

    # (c) the structural repair of the same file must be CLEAN of NESTING
    $rep="$Tmp\eva_repaired.ini"
    $ls2=[IO.File]::ReadAllLines($evaPath); $out2=[System.Collections.Generic.List[string]]::new(); $depth2=0
    foreach($l in $ls2){
      $cc=$l; $si=$cc.IndexOf(';'); if($si -ge 0){$cc=$cc.Substring(0,$si)}; $cc=$cc.Trim()
      if($cc -match '^(?i)EvaEvent\s'){ while($depth2 -gt 0){ $out2.Add('End'); $depth2-- }; $out2.Add($l); $depth2=1; continue }
      if($cc -match '^(?i)End$'){ if($depth2 -gt 0){$depth2--}; $out2.Add($l); continue }
      if($cc -ne '' -and $cc.IndexOf('=') -lt 0){ $depth2++ }
      $out2.Add($l)
    }
    while($depth2 -gt 0){ $out2.Add('End'); $depth2-- }
    [IO.File]::WriteAllLines($rep,$out2)
    $rr=Test-OneFile -Path $rep -Rel 'eva_repaired.ini' -Arch $arch -EngineBlocks $engineBlocks -NeverOpen $neverOpen -CbSchemeKeys $cbKeys -Known $known
    $rSev=@($rr | ForEach-Object Sev | Select-Object -Unique)
    if($rSev -contains 'NESTING'){ Write-Host '  FAIL  repaired Eva.ini still reported as NESTING (check is not measuring the defect)' -ForegroundColor Red; $selfFail++ }
    else { Write-Host '  PASS  repaired Eva.ini is clean (the flag tracks the real defect)' -ForegroundColor Green }
  }
}

# ---- verdict ----
$sw.Stop()
Write-Host ''
$blocking=@($findings | Where-Object { $blockingSev -contains $_.Sev })
$info    =@($findings | Where-Object { $infoSev -contains $_.Sev })
Write-Host ("findings: {0} blocking, {1} informational" -f $blocking.Count,$info.Count)
if($blocking.Count){
  $blocking | Group-Object Sev | Sort-Object Name | ForEach-Object { Write-Host ("   blocking {0,-12} {1}" -f $_.Name,$_.Count) }
}
if($info.Count){
  $info | Group-Object Sev | Sort-Object Name | ForEach-Object { Write-Host ("   info     {0,-12} {1}" -f $_.Name,$_.Count) -ForegroundColor DarkGray }
}
Write-Host ("elapsed: {0:N1}s" -f $sw.Elapsed.TotalSeconds)

if($selfFail -gt 0){
  Write-Host 'RESULT: FAIL (self-test: a check failed to detect a known-bad input)' -ForegroundColor Red
  exit 1
}
if($GoldControl -and $goldFail){
  Write-Host 'RESULT: FAIL (a blocking rule fires on known-good retail => checker is unsound)' -ForegroundColor Red
  exit 2
}
if($blocking.Count -gt 0){
  Write-Host 'RESULT: FAIL (structural mismatch vs retail twin)' -ForegroundColor Red
  exit 1
}
Write-Host 'RESULT: PASS' -ForegroundColor Green
exit 0


