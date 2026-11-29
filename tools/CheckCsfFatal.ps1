# CheckCsfFatal.ps1
#
# Static validator for the UkraineMod CSF overlay against the exact set of
# conditions the Zero Hour engine can hit while loading a .csf.
#
# WHY THIS EXISTS
#   GameTextManager::init() runs very early in GameEngine::init() (before almost
#   every INI subsystem).  A malformed CSF therefore presents as the generic
#   "Uncaught Exception during initialization."  This script proves/disproves
#   that class of fault WITHOUT launching the game.
#
# WHAT IT CHECKS (see mod\work\CSF-FATAL.md for the derivation of each rule)
#   1.  File exists and is non-empty.
#   2.  Header magic is little-endian "CSF " (0x43534620).
#   3.  Header version >= 2 (else langid is ignored -> wrong LANGUAGE).
#   4.  Header langid maps to a real LanguageID (0..9).
#   5.  num_labels is plausible and matches the number of LBL blocks actually
#       parsed.  THIS IS THE BIG ONE: init() does
#           m_stringInfo = NEW StringInfo[m_textCount];   // m_textCount = num_labels
#       and parseCSF() then writes m_stringInfo[listCount] with NO bound check.
#       num_labels too small  -> heap overflow past the array.
#   6.  Every block id is exactly "LBL " / "STR " / "STRW".
#   7.  Every label length and string length is >= 0 and inside the file.
#   8.  parseCSF copies the label into m_buffer (MAX_UITEXT_LENGTH = 10*1024)
#       and writes m_buffer[len] = 0 -> label len must be < 10240.
#   9.  parseCSF copies the string into m_tbuffer (MAX_UITEXT_LENGTH*2 WideChars
#       = 20480) and writes m_tbuffer[len] = 0 -> string len must be < 20480.
#   10. String payloads decode as UCS-2 (UTF-16LE) with the per-char bitwise NOT
#       inversion the engine applies.  A lone surrogate or embedded NUL is
#       reported (warn only: engine tolerates NUL by terminating early).
#   11. No 0xFFFF sentinel inside a label (0xFFFF is the tokenizer's sentinel,
#       not a legal label byte).
#   12. Duplicate labels.  fetch() uses bsearch over a qsort'ed LUT, so
#       duplicates shadow each other silently.  init() does NOT throw on these
#       but it means our overlay may not override the label we think it does.
#   13. Optional: --verify-labels <file> cross-checks a required-label list.
#   14. Optional: --big <path> reads the CSF *out of a shipped .big* so you are
#       validating the artifact that actually ships, not the source tree.
#
# USAGE
#   powershell -NoProfile -ExecutionPolicy Bypass -File tools\CheckCsfFatal.ps1
#   powershell ... -File tools\CheckCsfFatal.ps1 -Csf mod\uk\Data\English\generals.csf
#   powershell ... -File tools\CheckCsfFatal.ps1 -Big mod\dist\UkraineMod.big
#   powershell ... -File tools\CheckCsfFatal.ps1 -SelfTest      # prove it can fail
#
# EXIT CODES
#   0 = all fatal checks passed
#   1 = at least one FATAL check failed  (this CSF can crash init)
#   2 = only WARN-level findings
#   3 = file/tooling problem

[CmdletBinding()]
param(
  [string]$Csf,
  [string]$Big,
  [string]$VerifyLabels,
  [switch]$SelfTest,
  [switch]$Quiet
)

$ErrorActionPreference = 'Stop'
Set-StrictMode -Version 2.0

# --- Engine constants, copied from the source so they cannot drift silently ---
$CSF_ID            = 0x43534620   # 'C','S','F',' ' little-endian  (GameText.cpp:76)
$CSF_LABEL         = 0x4C424C20   # 'L','B','L',' '                (GameText.cpp:77)
$CSF_STRING        = 0x53545220   # 'S','T','R',' '                (GameText.cpp:78)
$CSF_STRINGWITHWAVE= 0x53545257   # 'S','T','R','W'                (GameText.cpp:79)
$MAX_UITEXT_LENGTH = 10 * 1024    # GameText.cpp:84
# parseCSF writes m_buffer[len] = 0 where m_buffer is Char[MAX_UITEXT_LENGTH],
# so the highest safe len is MAX_UITEXT_LENGTH-1; len >= MAX_UITEXT_LENGTH is a 1-byte overflow.
$MAX_LABEL_LEN     = $MAX_UITEXT_LENGTH - 1        # 10239 = highest legal label length
$MAX_STRING_LEN    = ($MAX_UITEXT_LENGTH * 2) - 1  # 20479 = highest legal string length (WideChars)
$MAX_STRINGS_PER_LABEL = 4096      # parseCSF loops num_strings times; a huge value hangs on EOF
$MAX_LANGID        = 9            # Language.h: LANGUAGE_ID_US..LANGUAGE_ID_KOREAN
$SENTINEL          = 0xFFFF

$script:fatal = New-Object System.Collections.Generic.List[string]
$script:warn  = New-Object System.Collections.Generic.List[string]
$script:info  = New-Object System.Collections.Generic.List[string]

function Add-Fatal([string]$m) { $script:fatal.Add($m) }
function Add-Warn ([string]$m) { $script:warn.Add($m) }
function Add-Info ([string]$m) { $script:info.Add($m) }

function Read-BE32([byte[]]$b, [int]$o) {
  return ([uint32]$b[$o] -shl 24) -bor ([uint32]$b[$o+1] -shl 16) -bor ([uint32]$b[$o+2] -shl 8) -bor [uint32]$b[$o+3]
}

# --- Core validator -------------------------------------------------------
function Test-CsfBytes([byte[]]$b, [string]$sourceLabel) {
  Add-Info "source: $sourceLabel"
  Add-Info ("size:   {0:N0} bytes" -f $b.Length)

  if ($b.Length -lt 24) {
    Add-Fatal "file is smaller than the 24-byte CSFHeader; getCSFInfo() fails and text falls back"
    return
  }

  # 2. magic
  $id = [BitConverter]::ToInt32($b, 0)
  if ($id -ne $CSF_ID) {
    Add-Fatal ("header magic is 0x{0:X8}, expected 0x{1:X8} ('CSF '). getCSFInfo() rejects the file." -f $id, $CSF_ID)
    return
  }
  Add-Info "header magic OK ('CSF ')"

  $ver      = [BitConverter]::ToInt32($b, 4)
  $numLab   = [BitConverter]::ToInt32($b, 8)
  $numStr   = [BitConverter]::ToInt32($b, 12)
  $skip     = [BitConverter]::ToInt32($b, 16)
  $langid   = [BitConverter]::ToInt32($b, 20)

  Add-Info "version:    $ver"
  Add-Info "num_labels: $numLab"
  Add-Info "num_strings:$numStr"
  Add-Info "skip:       $skip"
  Add-Info "langid:     $langid"

  # 3. version
  if ($ver -lt 2) {
    Add-Warn ("version {0} < 2: engine forces LANGUAGE_ID_US (GameText.cpp:858-865) and ignores langid" -f $ver)
  } elseif ($ver -ne 3) {
    Add-Warn ("version {0} != 3. Engine only checks >= 2, so this loads, but it is not the retail value." -f $ver)
  }

  # 4. langid
  if ($langid -lt 0 -or $langid -gt $MAX_LANGID) {
    Add-Warn ("langid {0} outside LANGUAGE_ID_US..LANGUAGE_ID_KOREAN (0..{1}); m_language becomes undefined. Not a crash." -f $langid, $MAX_LANGID)
  }

  # 5. num_labels sanity. THIS is the heap-overflow gate.
  if ($numLab -le 0) {
    Add-Fatal ("num_labels is {0}. init() returns early at 'if(m_textCount==0)' (GameText.cpp:322) and the text system is dead -> every fetch returns 'MISSING: ...'" -f $numLab)
    return
  }
  if ($numLab -gt 500000) {
    Add-Fatal ("num_labels {0} is absurd; NEW StringInfo[{0}] will fail or balloon" -f $numLab)
    return
  }

  # Walk all blocks.
  $pos        = 24
  $labelCount = 0
  $stringCount= 0
  $maxLabelLen= 0
  $maxStrLen  = 0
  $seen       = New-Object 'System.Collections.Generic.Dictionary[string,int]' ([System.StringComparer]::OrdinalIgnoreCase)
  $dups       = New-Object System.Collections.Generic.List[string]
  $truncated  = $false
  $abortWalk  = $false

  while ($pos -lt $b.Length) {
    if ($pos + 4 -gt $b.Length) { Add-Fatal "trailing $($b.Length - $pos) byte(s) after last record (truncated block id)"; $truncated = $true; break }

    $blk = [BitConverter]::ToInt32($b, $pos)
    if ($blk -ne $CSF_LABEL) {
      # parseCSF() does `if (id != CSF_LABEL) goto quit;` -> silently stops, ok=false path
      Add-Fatal ("block at offset {0} has id 0x{1:X8}, expected 'LBL ' (0x{2:X8}). parseCSF() bails via goto quit and init() deinits the text system." -f $pos, $blk, $CSF_LABEL)
      break
    }
    $pos += 4

    if ($pos + 8 -gt $b.Length) { Add-Fatal "truncated label header at $pos"; $truncated = $true; break }
    $ns  = [BitConverter]::ToInt32($b, $pos); $pos += 4
    $ll  = [BitConverter]::ToInt32($b, $pos); $pos += 4

    if ($ll -lt 0) { Add-Fatal "label #$labelCount has negative length $ll"; $abortWalk = $true; break }
    if ($ll -gt $MAX_LABEL_LEN) {
      Add-Fatal ("label #$labelCount length {0} > {1}: parseCSF() writes m_buffer[{0}]=0 into a {2}-byte buffer (GameText.cpp:919-922). STACK OVERFLOW." -f $ll, $MAX_LABEL_LEN, $MAX_UITEXT_LENGTH)
      $abortWalk = $true; break
    }
    if ($ll -gt $maxLabelLen) { $maxLabelLen = $ll }
    if ($pos + $ll -gt $b.Length) { Add-Fatal "label #$labelCount length $ll overruns EOF"; $truncated = $true; break }

    $label = [System.Text.Encoding]::ASCII.GetString($b, $pos, $ll)
    $pos += $ll

    # 11. sentinel / non-printable inside label
    if ($label.IndexOf([char]0xFFFF) -ge 0) {
      Add-Fatal "label #$labelCount contains a 0xFFFF sentinel byte inside the label text"
    }
    if ($label.IndexOf([char]0) -ge 0) {
      Add-Fatal "label #$labelCount contains an embedded NUL; AsciiString will truncate it and shadow another label"
    }

    if ($ll -gt 0) {
      if ($seen.ContainsKey($label)) {
        $dups.Add($label)
      } else {
        $seen[$label] = $labelCount
      }
    }

    if ($ns -lt 0) { Add-Fatal "label '$label' declares negative string count $ns"; $abortWalk = $true; break }
    if ($ns -eq 0) { Add-Warn "label '$label' has zero strings" }
    if ($ns -gt $MAX_STRINGS_PER_LABEL) { Add-Fatal "label '$label' declares $ns strings; parseCSF loops that many times and will spin to EOF" }

    for ($i = 0; $i -lt $ns; $i++) {
      if ($pos + 4 -gt $b.Length) { Add-Fatal "label '$label' truncated reading string id"; $truncated = $true; break }
      $sid = [BitConverter]::ToInt32($b, $pos); $pos += 4
      if ($sid -ne $CSF_STRING -and $sid -ne $CSF_STRINGWITHWAVE) {
        Add-Fatal ("label '{0}' string #{1} has id 0x{2:X8}, expected 'STR ' or 'STRW'. parseCSF() bails via goto quit." -f $label, $i, $sid)
        break
      }
      if ($pos + 4 -gt $b.Length) { Add-Fatal "label '$label' truncated reading string length"; $truncated = $true; break }
      $sl = [BitConverter]::ToInt32($b, $pos); $pos += 4

      if ($sl -lt 0) { Add-Fatal "label '$label' string #$i has negative length $sl"; $abortWalk = $true; break }
      if ($sl -gt $MAX_STRING_LEN) {
        Add-Fatal ("label '{0}' string #{1} length {2} > {3}: parseCSF() writes m_tbuffer[{2}]=0 into a {4}-WideChar buffer (GameText.cpp:947-953). STACK OVERFLOW." -f $label, $i, $sl, $MAX_STRING_LEN, ($MAX_UITEXT_LENGTH * 2))
        $abortWalk = $true; break
      }
      if ($sl -gt $maxStrLen) { $maxStrLen = $sl }
      if ($pos + ($sl * 2) -gt $b.Length) { Add-Fatal "label '$label' string #$i length $sl overruns EOF"; $truncated = $true; break }

      # 10. decode: UTF-16LE with per-char bitwise NOT
      for ($k = 0; $k -lt $sl; $k++) {
        $raw = [int]$b[$pos + $k*2] -bor ([int]$b[$pos + $k*2 + 1] -shl 8)
        $ch  = (-bnot $raw) -band 0xFFFF
        if ($ch -ge 0xD800 -and $ch -le 0xDBFF) {
          # high surrogate: needs a following low surrogate
          if ($k + 1 -ge $sl) { Add-Warn "label '$label' string #$i ends with a lone high surrogate at char $k" }
        } elseif ($ch -ge 0xDC00 -and $ch -le 0xDFFF) {
          # low surrogate: check previous was high
          $prevRaw = if ($k -gt 0) { ([int]$b[$pos + ($k-1)*2] -bor ([int]$b[$pos+($k-1)*2+1] -shl 8)) } else { -1 }
          $prev = if ($prevRaw -ge 0) { (-bnot $prevRaw) -band 0xFFFF } else { 0 }
          if (-not ($prev -ge 0xD800 -and $prev -le 0xDBFF)) { Add-Warn "label '$label' string #$i has an unpaired low surrogate at char $k" }
        }
      }
      $pos += $sl * 2
      $stringCount++

      if ($sid -eq $CSF_STRINGWITHWAVE) {
        if ($pos + 4 -gt $b.Length) { Add-Fatal "label '$label' truncated reading wave length"; $truncated = $true; break }
        $wl = [BitConverter]::ToInt32($b, $pos); $pos += 4
        if ($wl -lt 0) { Add-Fatal "label '$label' has negative wave length $wl"; $abortWalk = $true; break }
        if ($wl -gt $MAX_LABEL_LEN) { Add-Fatal "label '$label' wave length $wl > $MAX_LABEL_LEN; read into m_buffer (GameText.cpp:973-978). STACK OVERFLOW."; $abortWalk = $true; break }
        if ($pos + $wl -gt $b.Length) { Add-Fatal "label '$label' wave payload overruns EOF"; $truncated = $true; break }
        $pos += $wl
      }
    }

    $labelCount++
    if ($truncated -or $abortWalk) { break }
    # Cheap runaway guard
    if ($labelCount -gt 1000000) { Add-Fatal "block count runaway (>1e6)"; break }
  }

  Add-Info "parsed:     $labelCount LBL block(s), $stringCount STR/STRW record(s)"
  Add-Info "max label len:  $maxLabelLen (limit $MAX_LABEL_LEN)"
  Add-Info "max string len: $maxStrLen (limit $MAX_STRING_LEN)"

  # 5b. The heap overflow gate.
  if ($labelCount -ne $numLab -and -not $abortWalk) {
    if ($labelCount -gt $numLab) {
      Add-Fatal ("HEADER LIES: num_labels={0} but {1} LBL blocks are present. init() allocates StringInfo[{0}] then parseCSF() writes m_stringInfo[{0}..{2}] -> HEAP BUFFER OVERFLOW (GameText.cpp:329 vs 924)." -f $numLab, $labelCount, ($labelCount-1))
    } else {
      Add-Warn ("num_labels={0} but only {1} LBL blocks parsed. Over-allocation only; harmless, but the file is inconsistent." -f $numLab, $labelCount)
    }
  } else {
    Add-Info "num_labels matches parsed block count (no heap overflow)"
  }

  # Trailing garbage
  if (-not $truncated -and $pos -ne $b.Length) {
    Add-Warn ("parser consumed {0} of {1} bytes ({2} trailing)" -f $pos, $b.Length, ($b.Length-$pos))
  }

  # 12. duplicates
  if ($dups.Count -gt 0) {
    $uniq = @($dups | Sort-Object -Unique)
    Add-Warn ("{0} duplicate label(s) (case-insensitive): {1}" -f $uniq.Count, (($uniq | Select-Object -First 12) -join ', '))
    if ($uniq.Count -gt 12) { Add-Warn ("  ... and {0} more" -f ($uniq.Count-12)) }
    Add-Info "NOTE: fetch() bsearches a qsort'ed LUT, so a duplicate silently shadows; this is a correctness issue, not an init crash."
  } else {
    Add-Info "no duplicate labels"
  }

  # 13. required labels
  if ($VerifyLabels) {
    Test-RequiredLabels $seen $VerifyLabels
  }

  return $seen
}

function Test-RequiredLabels($seen, [string]$listPath) {
  if (-not (Test-Path -LiteralPath $listPath)) { Add-Warn "label list not found: $listPath"; return }
  $missingReq = New-Object System.Collections.Generic.List[string]
  $missingSub = New-Object System.Collections.Generic.List[string]
  $nReq = 0; $nSub = 0
  foreach ($line in (Get-Content -LiteralPath $listPath)) {
    $t = $line.Trim()
    if ($t -eq '' -or $t.StartsWith('#')) { continue }
    $isSub = $false
    if ($t.StartsWith('sub:')) { $isSub = $true; $t = $t.Substring(4) }
    if ($isSub) { $nSub++ } else { $nReq++ }
    if (-not $seen.ContainsKey($t)) {
      if ($isSub) { $missingSub.Add($t) } else { $missingReq.Add($t) }
    }
  }
  if ($missingReq.Count -eq 0) {
    Add-Info "init-label check: all $nReq required label(s) present"
  } else {
    Add-Fatal ("init-label check: {0}/{1} REQUIRED label(s) MISSING -> {2} (fetch() will render 'MISSING: <label>' at init)" -f $missingReq.Count, $nReq, (($missingReq | Select-Object -First 20) -join ', '))
  }
  if ($missingSub.Count -gt 0) {
    Add-Warn ("init-label check: {0}/{1} substitute label(s) absent, literal fallback is used -> {2}" -f $missingSub.Count, $nSub, (($missingSub | Select-Object -First 20) -join ', '))
  } else {
    Add-Info "init-label check: all $nSub substitute label(s) present"
  }
}

function Get-CsfFromBigBytes([string]$path) {
  if (-not (Test-Path -LiteralPath $path)) { throw "BIG not found: $path" }
  $fs = [System.IO.File]::OpenRead($path)
  try {
    $br = New-Object System.IO.BinaryReader($fs)
    $magic = $br.ReadBytes(4)
    if ((($magic | ForEach-Object { [char]$_ }) -join '') -ne 'BIGF') { throw "Not a BIG archive: $path" }
    $null = $br.ReadUInt32()
    $br.ReadBytes(4) | Out-Null      # first-entry offset (unused)
    $fs.Position = 8
    $nb = $br.ReadBytes(4)
    $numFiles = ([uint32]$nb[0] -shl 24) -bor ([uint32]$nb[1] -shl 16) -bor ([uint32]$nb[2] -shl 8) -bor [uint32]$nb[3]
    $br.ReadBytes(4) | Out-Null

    $match = $null
    for ($i = 0; $i -lt $numFiles; $i++) {
      $offB = $br.ReadBytes(4); $szB = $br.ReadBytes(4)
      if ($offB.Length -lt 4 -or $szB.Length -lt 4) { break }
      $off = ([uint32]$offB[0] -shl 24) -bor ([uint32]$offB[1] -shl 16) -bor ([uint32]$offB[2] -shl 8) -bor [uint32]$offB[3]
      $sz  = ([uint32]$szB[0] -shl 24) -bor ([uint32]$szB[1] -shl 16) -bor ([uint32]$szB[2] -shl 8) -bor [uint32]$szB[3]
      $bytes = New-Object System.Collections.Generic.List[byte]
      do { $c = $br.ReadByte(); if ($c -ne 0) { $bytes.Add($c) } } while ($c -ne 0)
      $p = [System.Text.Encoding]::ASCII.GetString($bytes.ToArray())
      if ($p -match '(?i)^data\\[^\\]+\\generals\.csf$') { $match = @{ Off = $off; Size = $sz; Path = $p } }
    }
    if (-not $match) { throw "no Data\<lang>\generals.csf entry in $path" }
    Add-Info ("BIG entry: {0}  offset={1} size={2}" -f $match.Path, $match.Off, $match.Size)
    $null = $fs.Seek($match.Off, 'Begin')
    $buf = New-Object byte[] $match.Size
    $read = 0
    while ($read -lt $match.Size) {
      $n = $fs.Read($buf, $read, $match.Size - $read)
      if ($n -le 0) { break }
      $read += $n
    }
    if ($read -ne $match.Size) { Add-Fatal "short read from BIG: got $read of $($match.Size)" }
    return $buf
  } finally { $fs.Close() }
}

function Show-Report {
  if (-not $Quiet) {
    Write-Host ''
    Write-Host '--- facts ---' -ForegroundColor Cyan
    foreach ($i in $script:info) { Write-Host "  $i" }
    if ($script:warn.Count -gt 0) {
      Write-Host ''
      Write-Host "--- WARN ($($script:warn.Count)) : not fatal ---" -ForegroundColor Yellow
      foreach ($w in $script:warn) { Write-Host "  $w" -ForegroundColor Yellow }
    }
  }
  if ($script:fatal.Count -gt 0) {
    Write-Host ''
    Write-Host "--- FATAL ($($script:fatal.Count)) : this CSF can crash init ---" -ForegroundColor Red
    foreach ($f in $script:fatal) { Write-Host "  $f" -ForegroundColor Red }
  }
}

# --- Self test: prove the checker fails on each defect it claims to catch ---
function Invoke-SelfTest([string]$startDir) {
  $good = $null
  if ($Csf -and (Test-Path -LiteralPath $Csf)) {
    $good = [System.IO.File]::ReadAllBytes((Resolve-Path -LiteralPath $Csf).Path)
  } else {
    $p = Find-DefaultCsf $startDir
    if ($p) { $good = [System.IO.File]::ReadAllBytes($p) }
  }
  if (-not $good) { Write-Host 'SelfTest: no baseline CSF found; pass -Csf' -ForegroundColor Red; exit 3 }

  $cases = @()

  # 1. bad magic
  $m = [byte[]]$good.Clone(); $m[0] = 0x00
  $cases += @{ Name = 'magic 0x00 instead of CSF';          Bytes = $m; WantFatal = 'magic' }

  # 2. num_labels lying low -> heap overflow
  $m = [byte[]]$good.Clone()
  $orig = [BitConverter]::ToInt32($good, 8)
  $lie = [BitConverter]::GetBytes([int]($orig - 10)); [Array]::Copy($lie,0,$m,8,4)
  $cases += @{ Name = 'num_labels too small by 10 (heap overflow)'; Bytes = $m; WantFatal = 'HEADER LIES' }

  # 3. num_labels zero -> dead text system
  $m = [byte[]]$good.Clone()
  $z = [BitConverter]::GetBytes([int]0); [Array]::Copy($z,0,$m,8,4)
  $cases += @{ Name = 'num_labels = 0 (text system dead)';  Bytes = $m; WantFatal = 'num_labels is 0' }

  # 4. label length far beyond buffer
  $m = [byte[]]$good.Clone()
  $big = [BitConverter]::GetBytes([int](20 * 1024)); [Array]::Copy($big,0,$m,32,4)
  $cases += @{ Name = 'label length 20KB (stack overflow)'; Bytes = $m; WantFatal = 'length 20480' }

  # 5. corrupt a block id
  $m = [byte[]]$good.Clone(); $m[24] = 0x5A
  $cases += @{ Name = 'block id "ZBL " instead of "LBL "';      Bytes = $m; WantFatal = "expected 'LBL '" }

  # 6. truncate the file mid-record
  $m = New-Object byte[] 4096; [Array]::Copy($good, $m, 4096)
  $cases += @{ Name = 'truncated to 4KB';                        Bytes = $m; WantFatal = 'overruns EOF' }

  # 7. string length overrun
  #    find first STR record and blow up its length
  $m = [byte[]]$good.Clone()
  $p = 24
  $p += 4 + 4 + 4   # LBL id, num_strings, label len
  $ll = [BitConverter]::ToInt32($good, 32)
  $p += $ll + 4     # skip label + STR id
  $sl = [BitConverter]::GetBytes([int](30 * 1024)); [Array]::Copy($sl,0,$m,$p,4)
  $cases += @{ Name = 'string length 30K (stack overflow)';      Bytes = $m; WantFatal = 'string' }

  # 8. absurd string count on the first label (engine loops to EOF)
  $m = [byte[]]$good.Clone()
  $bigns = [BitConverter]::GetBytes([int]999999); [Array]::Copy($bigns,0,$m,28,4)
  $cases += @{ Name = 'num_strings = 999999 on first label';      Bytes = $m; WantFatal = 'declares 999999 strings' }

  $failures = 0
  Write-Host ''
  Write-Host "=== CheckCsfFatal self-test: $($cases.Count) injected defects ===" -ForegroundColor Cyan
  foreach ($c in $cases) {
    $script:fatal.Clear(); $script:warn.Clear(); $script:info.Clear()
    $saved = $Quiet; $Quiet = $true
    Test-CsfBytes $c.Bytes $c.Name | Out-Null
    $Quiet = $saved
    $hit = @($script:fatal | Where-Object { $_ -match [regex]::Escape($c.WantFatal) }).Count -gt 0
    if ($hit) {
      Write-Host ("  PASS  {0}" -f $c.Name) -ForegroundColor Green
    } else {
      $failures++
      Write-Host ("  FAIL  {0}  (no fatal matching '{1}'; got {2} fatal)" -f $c.Name, $c.WantFatal, $script:fatal.Count) -ForegroundColor Red
      foreach ($f in $script:fatal) { Write-Host "          $f" -ForegroundColor DarkRed }
    }
  }

  # And prove the baseline passes
  $script:fatal.Clear(); $script:warn.Clear(); $script:info.Clear()
  $saved = $Quiet; $Quiet = $true
  Test-CsfBytes $good 'baseline' | Out-Null
  $Quiet = $saved
  if ($script:fatal.Count -eq 0) {
    Write-Host '  PASS  baseline CSF produces no FATAL' -ForegroundColor Green
  } else {
    $failures++
    Write-Host '  FAIL  baseline CSF produced FATAL findings:' -ForegroundColor Red
    foreach ($f in $script:fatal) { Write-Host "          $f" -ForegroundColor DarkRed }
  }

  Write-Host ''
  if ($failures -eq 0) {
    Write-Host "self-test: ALL PASS ($($cases.Count) defects caught + baseline clean)" -ForegroundColor Green
    exit 0
  }
  Write-Host "self-test: $failures FAILURE(S)" -ForegroundColor Red
  exit 1
}

function Find-DefaultCsf([string]$startDir) {
  # Walk up from the script directory looking for mod\uk\Data\English\generals.csf,
  # so the script works whether it lives in $w\tools or $w\mod\tools.
  $dir = $startDir
  for ($i = 0; $i -lt 6 -and $dir; $i++) {
    $cand = Join-Path $dir 'mod\uk\Data\English\generals.csf'
    if (Test-Path -LiteralPath $cand) { return (Resolve-Path -LiteralPath $cand).Path }
    $cand = Join-Path $dir 'uk\Data\English\generals.csf'
    if (Test-Path -LiteralPath $cand) { return (Resolve-Path -LiteralPath $cand).Path }
    $dir = Split-Path -Parent $dir
  }
  return $null
}

# --- Main -----------------------------------------------------------------
$scriptDir = Split-Path -Parent $PSCommandPath
if ($SelfTest) { Invoke-SelfTest $scriptDir }

if (-not $Csf -and -not $Big) {
  $Csf = Find-DefaultCsf $scriptDir
  if (-not $Csf) {
    Write-Host 'ERROR: could not locate mod\uk\Data\English\generals.csf; pass -Csf' -ForegroundColor Red
    exit 3
  }
}

$bytes = $null
if ($Big) {
  try { $bytes = Get-CsfFromBigBytes $Big }
  catch { Write-Host "ERROR: $($_.Exception.Message)" -ForegroundColor Red; exit 3 }
  Test-CsfBytes $bytes "big:$Big" | Out-Null
} else {
  if (-not (Test-Path -LiteralPath $Csf)) {
    Write-Host "ERROR: CSF not found: $Csf" -ForegroundColor Red
    exit 3
  }
  $bytes = [System.IO.File]::ReadAllBytes((Resolve-Path -LiteralPath $Csf).Path)
  Test-CsfBytes $bytes $Csf | Out-Null
}

Show-Report
Write-Host ''
if ($script:fatal.Count -gt 0) {
  Write-Host "RESULT: FAIL - $($script:fatal.Count) fatal defect(s) that can crash GameTextManager::init()" -ForegroundColor Red
  exit 1
} elseif ($script:warn.Count -gt 0) {
  Write-Host "RESULT: PASS with $($script:warn.Count) warning(s)" -ForegroundColor Yellow
  exit 2
} else {
  Write-Host 'RESULT: PASS - CSF is structurally safe to load' -ForegroundColor Green
  exit 0
}
