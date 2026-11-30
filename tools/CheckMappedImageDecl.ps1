# CheckMappedImageDecl.ps1 - THE gate this bug class was missing.
#
# THE BUG IT EXISTS TO CATCH
#   A MappedImage declares `TextureWidth = 64` but the .tga it names is really 48x48.
#   Coords = 0,0,48,48 then reads a window the texture does not have. Even where the engine
#   happens to clamp instead of faulting, the declaration is a lie and the art can render
#   offset, smeared, or with a garbage band. This was live in the tree for the three
#   faction-select portraits and was found by eye, not by a gate.
#
# WHAT IT CHECKS (per MappedImage block X: Texture=T, TextureWidth/Height=W,H, Coords=L,T,R,B)
#   1. EXISTS    - T resolves to a real .tga in Art\Textures (or is knowingly inherited retail)
#   2. DECLARED  - W,H equals the header's real pixel dimensions
#   3. BOUNDS    - Coords R<=W and B<=H  (the out-of-bounds read itself)
#   4. ORIGIN    - Coords L>=0, T>=0
#
# Self-test injects a broken case and asserts the check FIRES. A check that has never
# failed is not a check.
param(
  [string]$Tree   = '',
  [string]$Big    = '',                    # optional: audit a packed archive instead of the tree
  [switch]$SelfTest,
  [switch]$Quiet
)
$ErrorActionPreference='Stop'
if (-not $Tree) { $Tree = (Resolve-Path (Join-Path $PSScriptRoot '..')).Path }
$state = @{ Fail=0; Warn=0; Checked=0; Problems=@() }

function Read-TgaHdr([byte[]]$b, [int]$o) {
  if ($b.Length -lt ($o+18)) { return $null }
  [pscustomobject]@{
    W = [int]$b[$o+12] + 256*[int]$b[$o+13]
    H = [int]$b[$o+14] + 256*[int]$b[$o+15]
    Bpp = [int]$b[$o+16]
    Type = [int]$b[$o+2]
  }
}

# Duplicate MappedImage names are also caught by tools\CheckDuplicates.ps1 (overlay-wide).
# This gate repeats the check so a decl-only run cannot PASS on silent double-defines.
function Find-DuplicateMappedImages([object[]]$blocks) {
  $seen = @{}
  $dups = New-Object System.Collections.Generic.List[string]
  for ($ix = 0; $ix -lt $blocks.Count; $ix++) {
    $b = $blocks[$ix]
    $k = $b.Name.ToLower()
    if ($seen.ContainsKey($k)) {
      $dups.Add(('{0} (first at block index {1}, again at {2})' -f $b.Name, $seen[$k], $ix))
    } else {
      $seen[$k] = $ix
    }
  }
  return @($dups | Sort-Object -Unique)
}

function Get-MappedImageBlocks([string]$text) {
  $lines = $text -split "`r?`n"
  $out = @()
  for ($i=0; $i -lt $lines.Count; $i++) {
    if ($lines[$i] -match '^\s*MappedImage\s+(\S+)\s*$') {
      $name = $Matches[1]
      $blk = [ordered]@{ Name=$name; Line=$i+1; Texture=$null; TW=$null; TH=$null; C=$null }
      for ($j=$i+1; $j -lt $lines.Count; $j++) {
        $ln = $lines[$j]
        if ($ln -match '^\s*End\s*$') { break }
        if ($ln -match '^\s*Texture\s*=\s*(\S+)')          { $blk.Texture = $Matches[1] }
        elseif ($ln -match '^\s*TextureWidth\s*=\s*(-?\d+)')  { $blk.TW = [int]$Matches[1] }
        elseif ($ln -match '^\s*TextureHeight\s*=\s*(-?\d+)') { $blk.TH = [int]$Matches[1] }
        elseif ($ln -match '^\s*Coords\s*=\s*(.+)$')       { $blk.C = $Matches[1].Trim() }
      }
      $out += [pscustomobject]$blk
    }
  }
  return $out
}

function Parse-Coords([string]$spec) {
  if (-not $spec) { return $null }
  $r = @{ L=$null; T=$null; R=$null; B=$null }
  foreach ($m in [regex]::Matches($spec,'(Left|Top|Right|Bottom)\s*:\s*(-?\d+)')) {
    $r[$m.Groups[1].Value.Substring(0,1)] = [int]$m.Groups[2].Value
  }
  # Righti/Bottomi spelling used by the engine for inclusive ends
  foreach ($m in [regex]::Matches($spec,'(Righti|Bottomi)\s*:\s*(-?\d+)')) {
    $k = if ($m.Groups[1].Value -eq 'Righti') { 'R' } else { 'B' }
    $r[$k] = [int]$m.Groups[2].Value
  }
  if ($null -eq $r.L -and $null -eq $r.T -and $null -eq $r.R -and $null -eq $r.B) { return $null }
  return $r
}

function Test-Blocks($blocks, [hashtable]$texMap, [string]$label) {
  $fail=0; $warn=0; $checked=0; $probs=@()
  foreach ($b in $blocks) {
    $checked++
    if (-not $b.Texture) { continue }
    $tex = $b.Texture
    # only audit our own namespace; retail textures are inherited and not ours to police
    if ($tex -notmatch '^(ukr_|Zelensky|Hrom|Melnyk)') { continue }
    if (-not $texMap.ContainsKey($tex)) {
      $probs += "MISSING  $($b.Name) (L$($b.Line)) -> '$tex' not found in Art\Textures"
      $fail++; continue
    }
    $h = $texMap[$tex]
    if (-not $h) { continue }
    if ($null -ne $b.TW -and $b.TW -ne $h.W) {
      $probs += "DECLARED $($b.Name) (L$($b.Line)) TextureWidth=$($b.TW) but '$tex' is $($h.W)px wide"
      $fail++
    }
    if ($null -ne $b.TH -and $b.TH -ne $h.H) {
      $probs += "DECLARED $($b.Name) (L$($b.Line)) TextureHeight=$($b.TH) but '$tex' is $($h.H)px high"
      $fail++
    }
    $c = Parse-Coords $b.C
    if ($c) {
      $dW = if ($null -ne $b.TW) { $b.TW } else { $h.W }
      $dH = if ($null -ne $b.TH) { $b.TH } else { $h.H }
      if ($null -ne $c.R -and $c.R -gt $dW) {
        $probs += "OOB      $($b.Name) (L$($b.Line)) Coords Right=$($c.R) > TextureWidth=$dW  <-- OUT-OF-BOUNDS READ"
        $fail++
      }
      if ($null -ne $c.B -and $c.B -gt $dH) {
        $probs += "OOB      $($b.Name) (L$($b.Line)) Coords Bottom=$($c.B) > TextureHeight=$dH  <-- OUT-OF-BOUNDS READ"
        $fail++
      }
      if (($null -ne $c.L -and $c.L -lt 0) -or ($null -ne $c.T -and $c.T -lt 0)) {
        $probs += "ORIGIN   $($b.Name) (L$($b.Line)) negative Coords origin"
        $fail++
      }
    }
  }
  return [pscustomobject]@{ Fail=$fail; Warn=$warn; Checked=$checked; Problems=$probs; Label=$label }
}

function Build-TexMap([string]$texDir) {
  $m = @{}
  Get-ChildItem $texDir -Filter *.tga -ErrorAction SilentlyContinue | ForEach-Object {
    $b = [IO.File]::ReadAllBytes($_.FullName)
    $m[$_.Name] = (Read-TgaHdr $b 0)
  }
  return $m
}

# ------------------------------------------------------------------ SELF TEST
if ($SelfTest) {
  Write-Host '=== SELF TEST: inject a broken MappedImage and prove the check fires ==='
  $fakeTex = 'ukr_selftest_fake.tga'
  $tempRoot = if ($env:TEMP) { $env:TEMP } elseif ($env:TMP) { $env:TMP } else { '/tmp' }
  $texDir  = Join-Path $tempRoot ('mi-selftest-' + [guid]::NewGuid().ToString('N').Substring(0,8))
  New-Item -ItemType Directory -Force $texDir | Out-Null
  # write a real 48x48 32bpp TGA
  $hdr = New-Object byte[] 18
  $hdr[2]=2; $hdr[12]=48; $hdr[14]=48; $hdr[16]=32; $hdr[17]=8
  $body = New-Object byte[] (48*48*4)
  [IO.File]::WriteAllBytes((Join-Path $texDir $fakeTex), ($hdr + $body))
  $texMap = Build-TexMap $texDir

  $good = @([pscustomobject]@{
    Name='UkrSelfTestGood'; Line=1; Texture=$fakeTex; TW=48; TH=48
    C='Left:0 Top:0 Right:48 Bottom:48'
  })
  $bad = @([pscustomobject]@{
    Name='UkrSelfTestBad'; Line=2; Texture=$fakeTex; TW=64; TH=64
    C='Left:0 Top:0 Right:48 Bottom:48'
  })
  $oob = @([pscustomobject]@{
    Name='UkrSelfTestOob'; Line=3; Texture=$fakeTex; TW=48; TH=48
    C='Left:0 Top:0 Right:96 Bottom:96'
  })

  $r1 = Test-Blocks $good $texMap 'good'
  $r2 = Test-Blocks $bad  $texMap 'bad'
  $r3 = Test-Blocks $oob  $texMap 'oob'
  Remove-Item -Recurse -Force $texDir -ErrorAction SilentlyContinue

  $pass = $true
  Write-Host ''
  Write-Host ("  case 1  CORRECT  (48px file, TextureWidth=48, Coords 48) : failures={0}  {1}" -f $r1.Fail, $(if($r1.Fail -eq 0){'OK (must NOT fire)'}else{'BROKEN - fired on good input'}))
  if ($r1.Fail -ne 0) { $pass = $false; $r1.Problems | ForEach-Object { Write-Host "     $_" } }

  Write-Host ("  case 2  DECLARED (48px file, TextureWidth=64)          : failures={0}  {1}" -f $r2.Fail, $(if($r2.Fail -ge 2){'OK (fired)'}else{'BROKEN - did not fire'}))
  if ($r2.Fail -lt 2) { $pass = $false }
  $r2.Problems | ForEach-Object { Write-Host "     $_" }

  Write-Host ("  case 3  OOB      (48px file, Coords 96,96)             : failures={0}  {1}" -f $r3.Fail, $(if($r3.Fail -ge 2){'OK (fired)'}else{'BROKEN - did not fire'}))
  if ($r3.Fail -lt 2) { $pass = $false }
  $r3.Problems | ForEach-Object { Write-Host "     $_" }

  $dupIni = @"
MappedImage UkrSelfTestDup
  Texture = $fakeTex
  TextureWidth = 48
  TextureHeight = 48
  Coords = Left:0 Top:0 Right:48 Bottom:48
End
MappedImage UkrSelfTestDup
  Texture = $fakeTex
  TextureWidth = 48
  TextureHeight = 48
  Coords = Left:0 Top:0 Right:48 Bottom:48
End
"@
  $dupBlocks = @(Get-MappedImageBlocks $dupIni)
  $dupNames = @(Find-DuplicateMappedImages $dupBlocks)
  $dupOk = ($dupNames.Count -gt 0)
  Write-Host ("  case 4  DUPLICATE (two MappedImage UkrSelfTestDup blocks)   : hits={0}  {1}" -f $dupNames.Count, $(if($dupOk){'OK (fired)'}else{'BROKEN - blind to duplicate'}))
  if (-not $dupOk) { $pass = $false }
  $dupNames | ForEach-Object { Write-Host "     $_" }

  Write-Host ''
  Write-Host '  (overlay-wide duplicate scan: tools\CheckDuplicates.ps1 -IniDir mod\uk\Data\INI)'
  Write-Host ''
  if ($pass) { Write-Host 'RESULT: PASS - the gate fires on broken input and stays silent on correct input' ; exit 0 }
  else       { Write-Host 'RESULT: FAIL - the gate is unreliable; do not trust its verdict' ; exit 1 }
}

# ------------------------------------------------------------------ NORMAL RUN
if ($Big) {
  # audit the PACKED archive: extract TGA headers straight out of the .big
  $bytes=[IO.File]::ReadAllBytes($Big)
  if([Text.Encoding]::ASCII.GetString($bytes,0,4) -ne 'BIGF'){ throw 'not a BIGF archive' }
  $n=[int](([uint32]$bytes[8] -shl 24) -bor ([uint32]$bytes[9] -shl 16) -bor ([uint32]$bytes[10] -shl 8) -bor [uint32]$bytes[11])
  $i=16; $all=@()
  for($k=0;$k -lt $n;$k++){
    $off=[int](([uint32]$bytes[$i] -shl 24) -bor ([uint32]$bytes[$i+1] -shl 16) -bor ([uint32]$bytes[$i+2] -shl 8) -bor [uint32]$bytes[$i+3])
    $sz=[int](([uint32]$bytes[$i+4] -shl 24) -bor ([uint32]$bytes[$i+5] -shl 16) -bor ([uint32]$bytes[$i+6] -shl 8) -bor [uint32]$bytes[$i+7])
    $i+=8; $j=$i; while($bytes[$j] -ne 0){$j++}
    $nm=[Text.Encoding]::ASCII.GetString($bytes,$i,$j-$i); $i=$j+1
    $all += [pscustomobject]@{Path=$nm;Off=$off;Size=$sz}
  }
  $texMap=@{}
  foreach($e in ($all | Where-Object { $_.Path -like 'Art\Textures\*.tga' })){
    $texMap[[IO.Path]::GetFileName($e.Path)] = (Read-TgaHdr $bytes $e.Off)
  }
  $blocks=@()
  foreach($e in ($all | Where-Object { $_.Path -like 'Data\INI\MappedImages\*' })){
    $t=[Text.Encoding]::ASCII.GetString($bytes,$e.Off,$e.Size)
    $blocks += Get-MappedImageBlocks $t
  }
  $label = "ARCHIVE $([IO.Path]::GetFileName($Big))"
} else {
  $texMap = Build-TexMap (Join-Path $Tree 'mod\uk\Art\Textures')
  $blocks = @()
  Get-ChildItem (Join-Path $Tree 'mod\uk\Data\INI\MappedImages') -Recurse -File -ErrorAction SilentlyContinue |
    Where-Object { $_.Extension -match '^\.(ini|INI)$' } | ForEach-Object {
      $blocks += Get-MappedImageBlocks ([IO.File]::ReadAllText($_.FullName))
    }
  $label = "TREE $Tree"
}

$dupHits = @(Find-DuplicateMappedImages $blocks)
$r = Test-Blocks $blocks $texMap $label
$r.Fail += $dupHits.Count
foreach ($d in $dupHits) { $r.Problems += "DUPLICATE $d" }
if (-not $Quiet) {
  Write-Host "CheckMappedImageDecl - $($r.Label)"
  Write-Host ("  MappedImage blocks parsed : {0}" -f $r.Checked)
  Write-Host ("  textures indexed          : {0}" -f $texMap.Count)
  Write-Host ''
}
foreach ($p in $r.Problems) { Write-Host "  $p" }
Write-Host ''
if ($r.Fail -eq 0) { Write-Host "RESULT: PASS - $($r.Checked) MappedImage blocks, 0 declaration/out-of-bounds defects"; exit 0 }
else { Write-Host "RESULT: FAIL - $($r.Fail) defect(s) across $($r.Checked) blocks"; exit 1 }
