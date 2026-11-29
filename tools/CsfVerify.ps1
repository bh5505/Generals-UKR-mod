<#
.SYNOPSIS
    Round-trip verifier for CsfEdit: compares an edited .csf against its source.

.DESCRIPTION
    Parses both files fully in memory (validating every record id, every length, and the
    exact-EOF condition) and checks:
      1. Both files parse cleanly to EOF with no bad record ids.
      2. Edited header: same id/version/skip/langid as source;
         num_labels  = source num_labels  + additions
         num_strings = source num_strings + additions
         (additions = pairs whose label is not present in the source).
      3. Every original label is still present in the edited file, in the SAME position,
         with the SAME first-string text (ordinal compare) - full scan, not just a sample.
      4. The appended tail of the edited file is exactly the new pairs from PairsFile,
         in file order, with exact text.
      5. 20 random original labels (seeded) are re-fetched from the edited file and must
         return their exact original text.
      6. If no in-place replacements happened, the first <source length> bytes of the
         edited file must be byte-identical to the source file (proves the original
         records were copied verbatim).

.PARAMETER A
    Source .csf (the original).
.PARAMETER B
    Edited .csf (the output of CsfEdit).
.PARAMETER PairsFile
    The TSV that was fed to CsfEdit (label<TAB>text per line).

.EXAMPLE
    .\CsfVerify.ps1 -A .\generals.csf -B .\new.csf -PairsFile .\pairs.tsv
#>
[CmdletBinding()]
param(
    [Parameter(Mandatory = $true)][string]$A,
    [Parameter(Mandatory = $true)][string]$B,
    [Parameter(Mandatory = $true)][string]$PairsFile
)

$ErrorActionPreference = 'Stop'
$failures = 0
function Check([bool]$ok, [string]$what, [string]$detail = '') {
    if ($ok) { Write-Output "PASS: $what" }
    else     { Write-Output "FAIL: $what $detail"; $script:failures++ }
}

function Invert-Bytes([byte[]]$raw) {
    # NOTE: the comma in `return ,$inv` is essential - without it PowerShell would
    # unroll the byte[] into the pipeline and the caller would re-collect it as
    # Object[], which .NET method binding then treats as a single object.
    $inv = New-Object byte[] $raw.Length
    for ($i = 0; $i -lt $raw.Length; $i++) { $inv[$i] = [byte](($raw[$i] -bxor 0xFF)) }
    return ,$inv
}

function Parse-Csf([string]$path) {
    $bytes = [System.IO.File]::ReadAllBytes($path)
    $size  = $bytes.Length
    $pos   = 0
    $hdrId = [BitConverter]::ToInt32($bytes, $pos); $pos += 4
    if ($hdrId -ne 0x43534620) { throw "Not a .csf file: bad header id 0x{0:X8} in '{1}'" -f $hdrId, $path }
    $version = [BitConverter]::ToInt32($bytes, $pos); $pos += 4
    $o = [pscustomobject]@{
        Path        = $path
        Id          = $hdrId
        Version     = $version
        NumLabels   = 0
        NumStrings  = 0
        Skip        = 0
        Langid      = 0
        FileBytes   = $bytes
        Labels      = New-Object System.Collections.Generic.List[object]
        ActualLabels  = 0
        ActualStrings = 0
        ExactEnd    = $false
    }
    $o.NumLabels  = [BitConverter]::ToInt32($bytes, $pos); $pos += 4
    $o.NumStrings = [BitConverter]::ToInt32($bytes, $pos); $pos += 4
    $o.Skip       = [BitConverter]::ToInt32($bytes, $pos); $pos += 4
    $o.Langid     = [BitConverter]::ToInt32($bytes, $pos); $pos += 4

    while ($pos -lt $size) {
        $recId = [BitConverter]::ToInt32($bytes, $pos); $pos += 4
        if ($recId -ne 0x4C424C20) { throw "BAD RECORD id 0x{0:X8} at offset {1} in '{2}'" -f $recId, ($pos - 4), $path }
        $nStrings = [BitConverter]::ToInt32($bytes, $pos); $pos += 4
        $labelLen = [BitConverter]::ToInt32($bytes, $pos); $pos += 4
        if ($labelLen -lt 0 -or $pos + $labelLen -gt $size) { throw "Bad label length at offset $pos in '$path'" }
        $label = [System.Text.Encoding]::ASCII.GetString($bytes, $pos, $labelLen)
        $pos += $labelLen
        $text = $null
        for ($k = 0; $k -lt $nStrings; $k++) {
            $strId = [BitConverter]::ToInt32($bytes, $pos); $pos += 4
            if ($strId -ne 0x53545220 -and $strId -ne 0x53545257) { throw "Bad string id 0x{0:X8} (label '{1}') in '{2}'" -f $strId, $label, $path }
            $sLen = [BitConverter]::ToInt32($bytes, $pos); $pos += 4
            if ($sLen -lt 0 -or $pos + $sLen * 2 -gt $size) { throw "Bad string length for label '$label' in '$path'" }
            if ($k -eq 0) {
                $raw = New-Object byte[] ($sLen * 2)
                [System.Array]::Copy($bytes, $pos, $raw, 0, $sLen * 2)
                $text = [System.Text.Encoding]::Unicode.GetString([byte[]](Invert-Bytes $raw))
            }
            $pos += $sLen * 2
            if ($strId -eq 0x53545257) {
                $wLen = [BitConverter]::ToInt32($bytes, $pos); $pos += 4
                if ($wLen -lt 0 -or $pos + $wLen -gt $size) { throw "Bad wave length for label '$label' in '$path'" }
                $pos += $wLen
            }
            $o.ActualStrings++
        }
        $o.ActualLabels++
        [void]$o.Labels.Add([pscustomobject]@{ Label = $label; Text = $text })
    }
    $o.ExactEnd = ($pos -eq $size)
    return $o
}

# ============================== load ==============================
Write-Output ("CsfVerify: A={0}" -f $A)
Write-Output ("             B={0}" -f $B)
$fa = Parse-Csf $A
$fb = Parse-Csf $B
Write-Output ("  A parsed: {0} labels, {1} strings (header {2}/{3}), exactEnd={4}" -f $fa.ActualLabels, $fa.ActualStrings, $fa.NumLabels, $fa.NumStrings, $fa.ExactEnd)
Write-Output ("  B parsed: {0} labels, {1} strings (header {2}/{3}), exactEnd={4}" -f $fb.ActualLabels, $fb.ActualStrings, $fb.NumLabels, $fb.NumStrings, $fb.ExactEnd)

$lines = [System.IO.File]::ReadAllLines($PairsFile, [System.Text.Encoding]::UTF8)
$pairs = New-Object System.Collections.Generic.List[object]
foreach ($line in $lines) {
    if ([string]::IsNullOrWhiteSpace($line)) { continue }
    $tab = $line.IndexOf([char]9)
    if ($tab -le 0) { throw "Malformed TSV line (need label<TAB>text): '$line'" }
    [void]$pairs.Add([pscustomobject]@{ Label = $line.Substring(0, $tab); Text = $line.Substring($tab + 1) })
}
$srcLabels = [System.Collections.Generic.HashSet[string]]::new([System.StringComparer]::Ordinal)
foreach ($l in $fa.Labels) { [void]$srcLabels.Add($l.Label) }
$newPairs  = @($pairs | Where-Object { -not $srcLabels.Contains($_.Label) })
$replCount = $pairs.Count - $newPairs.Count

# ============================== checks ==============================
Check $fa.ExactEnd "A parses cleanly to exact EOF"
Check $fb.ExactEnd "B parses cleanly to exact EOF"
Check ($fb.Id -eq 0x43534620 -and $fb.Version -eq $fa.Version -and $fb.Skip -eq $fa.Skip -and $fb.Langid -eq $fa.Langid) `
    "B header id/version/skip/langid unchanged" `
    ("(id=0x{0:X8} ver={1} skip={2} langid={3})" -f $fb.Id, $fb.Version, $fb.Skip, $fb.Langid)
Check ($fb.NumLabels -eq ($fa.NumLabels + $newPairs.Count)) `
    ("B header num_labels = {0} + {1} additions" -f $fa.NumLabels, $newPairs.Count) `
    ("(got {0}, want {1})" -f $fb.NumLabels, ($fa.NumLabels + $newPairs.Count))
Check ($fb.NumStrings -eq ($fa.NumStrings + $newPairs.Count)) `
    ("B header num_strings = {0} + {1} additions" -f $fa.NumStrings, $newPairs.Count) `
    ("(got {0}, want {1})" -f $fb.NumStrings, ($fa.NumStrings + $newPairs.Count))
Check ($fa.NumLabels -eq $fa.ActualLabels -and $fa.NumStrings -eq $fa.ActualStrings) "A header counts match actual records"
Check ($fb.NumLabels -eq $fb.ActualLabels -and $fb.NumStrings -eq $fb.ActualStrings) "B header counts match actual records"

# 3. all original labels present, same position, same text
$mismatch = 0
$firstBad = ''
$n = [Math]::Min($fa.Labels.Count, $fb.Labels.Count)
for ($i = 0; $i -lt $n; $i++) {
    if ($fa.Labels[$i].Label -cne $fb.Labels[$i].Label -or
        [string]::Compare($fa.Labels[$i].Text, $fb.Labels[$i].Text, [System.StringComparison]::Ordinal) -ne 0) {
        $mismatch++
        if ($firstBad -eq '') { $firstBad = "at index {0}: A='{1}' B='{2}'" -f $i, $fa.Labels[$i].Label, $fb.Labels[$i].Label }
    }
}
Check ((($fb.Labels.Count) -eq ($fa.Labels.Count + $newPairs.Count)) -and ($mismatch -eq 0)) `
    ("all {0} original labels present in B, same order, identical text" -f $fa.Labels.Count) `
    ("(B has {0} labels, {1} first-region mismatches, first: {2})" -f $fb.Labels.Count, $mismatch, $firstBad)

# 4. appended tail == new pairs in order
$tailOk = $true
$tailDetail = ''
if ($fb.Labels.Count -ge $fa.Labels.Count + $newPairs.Count) {
    for ($j = 0; $j -lt $newPairs.Count; $j++) {
        $bLabel = $fb.Labels[$fa.Labels.Count + $j]
        $want   = $newPairs[$j]
        if ($bLabel.Label -cne $want.Label -or
            [string]::Compare($bLabel.Text, $want.Text, [System.StringComparison]::Ordinal) -ne 0) {
            $tailOk = $false
            $tailDetail = "tail[{0}]: got '{1}' => '{2}', want '{3}' => '{4}'" -f $j, $bLabel.Label, $bLabel.Text, $want.Label, $want.Text
            break
        }
    }
}
else { $tailDetail = "B too short" }
Check $tailOk ("appended tail is exactly the {0} new pairs, in order, exact text" -f $newPairs.Count) $tailDetail

# 5. 20 random spot checks
$rng = New-Object System.Random(20261125)
$spot = New-Object System.Collections.Generic.List[int]
while ($spot.Count -lt 20) {
    $idx = $rng.Next($fa.Labels.Count)
    if (-not $spot.Contains($idx)) { $spot.Add($idx) }
}
$spotOk = $true
$spotDetail = ''
foreach ($idx in $spot) {
    # NOTE: local vars are named $spotA/$spotB on purpose - PowerShell variables are
    # case-insensitive, so a bare $a would clobber the $A path parameter.
    $spotA   = $fa.Labels[$idx]
    $spotB   = $fb.Labels[$idx]
    if ($spotA.Label -cne $spotB.Label -or
        [string]::Compare($spotA.Text, $spotB.Text, [System.StringComparison]::Ordinal) -ne 0) {
        $spotOk = $false
        $spotDetail = "spot[{0}] '{1}' mismatch" -f $idx, $spotA.Label
        break
    }
}
Check $spotOk "20 random-label spot checks (seed 20261125) return exact original text" $spotDetail
Write-Output ("  spot labels: {0}" -f (($spot | ForEach-Object { $fa.Labels[$_].Label }) -join ', '))

# 6. byte-identical record region when no replacements (the 24-byte header is
#    intentionally different: num_labels/num_strings were updated)
if ($replCount -eq 0) {
    $same = $true
    if ($fb.FileBytes.Length -lt $fa.FileBytes.Length) { $same = $false }
    else {
        for ($i = 24; $i -lt $fa.FileBytes.Length; $i++) {
            if ($fa.FileBytes[$i] -ne $fb.FileBytes[$i]) { $same = $false; break }
        }
    }
    Check $same ("record region of B (bytes 24..{0}) is byte-identical to A (verbatim copy)" -f $fa.FileBytes.Length)
}
else {
    Write-Output ("NOTE: {0} in-place replacement(s) present; byte-prefix check skipped" -f $replCount)
}

# ============================== verdict ==============================
Write-Output ''
if ($failures -eq 0) { Write-Output "RESULT: CLEAN - all checks passed" }
else                 { Write-Output ("RESULT: {0} CHECK(S) FAILED" -f $failures); exit 1 }
