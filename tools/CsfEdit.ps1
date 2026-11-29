<#
.SYNOPSIS
    Edits a C&C Generals / Zero Hour .csf game text file: replaces first-string text for
    existing labels (in place) and appends brand-new labels.

.DESCRIPTION
    Format (all multi-byte integers are little-endian Int32):
      CSFHeader (24 bytes): Int32 id=0x43534620, Int32 version, Int32 num_labels,
      Int32 num_strings, Int32 skip, Int32 langid
      then strictly sequential LABEL records until EOF:
        LABEL:  Int32 id=0x4C424C20, Int32 num_strings, Int32 len, <len ASCII bytes>
        STRING: Int32 id=0x53545220 (plain) or 0x53545257 (with wave),
                Int32 len (UTF-16 chars), len*2 bytes BIT-INVERTED UTF-16LE,
                [if wave: Int32 len2 + len2 ASCII bytes (wave/speech filename)]

    The input is parsed fully; every record id and every length field is validated and the
    parse must end exactly at EOF. Unmodified records are copied to the output as raw bytes
    (bit-for-bit); only replaced/added string texts are re-encoded (UTF-16LE, bit inverted).

    PairsFile is a UTF-8 TSV: label<TAB>text per line. The text is everything after the
    FIRST tab (so it may itself contain tabs). Blank lines are ignored. Labels are matched
    case-sensitively (ordinal).

    - If the label already exists in the input table, its FIRST string text is replaced in
      place: the label record keeps its position, its original string id (plain/wave), its
      wave filename and any extra string records. Counts as a replacement.
    - Otherwise a new LABEL record is appended at the end with exactly one plain STRING
      record (bit-inverted UTF-16LE text). Counts as an addition.
    - A duplicate label inside PairsFile is kept as a single addition (last text wins).

    Output header: id/version/skip/langid unchanged;
    num_labels  = input num_labels  + additions
    num_strings = input num_strings + additions   (each added label contributes 1 string)

.PARAMETER In
    Input .csf file (opened read-only; never modified).
.PARAMETER Out
    Output .csf file. Parent directory is created if missing.
.PARAMETER PairsFile
    TSV file with label<TAB>text rows.

.EXAMPLE
    .\CsfEdit.ps1 -In .\generals.csf -Out .\new.csf -PairsFile .\pairs.tsv
#>
[CmdletBinding()]
param(
    [Parameter(Mandatory = $true)][string]$In,
    [Parameter(Mandatory = $true)][string]$Out,
    [Parameter(Mandatory = $true)][string]$PairsFile
)

$ErrorActionPreference = 'Stop'

function Invert-Bytes([byte[]]$raw) {
    # NOTE: the comma in `return ,$inv` is essential - without it PowerShell would
    # unroll the byte[] into the pipeline and the caller would re-collect it as
    # Object[], which .NET method binding then treats as a single object.
    $inv = New-Object byte[] $raw.Length
    for ($i = 0; $i -lt $raw.Length; $i++) { $inv[$i] = [byte](($raw[$i] -bxor 0xFF)) }
    return ,$inv
}

function Write-StringRecord([System.IO.BinaryWriter]$bw, [int]$strId, [string]$text, [byte[]]$waveBytes) {
    # Writes one STRING record straight into the caller's writer:
    # id, len (UTF-16 chars), bit-inverted UTF-16LE text, and
    # [if $waveBytes != $null] Int32 len2 + len2 ASCII wave bytes.
    # All byte arrays stay in local variables on purpose: byte[] values that cross
    # the PowerShell pipeline get unrolled and break BinaryWriter overload binding.
    $u16 = [System.Text.Encoding]::Unicode.GetBytes($text)   # UTF-16LE, no BOM
    $bw.Write([int32]$strId)
    $bw.Write([int32]($u16.Length / 2))
    $inv = New-Object byte[] $u16.Length
    for ($i = 0; $i -lt $u16.Length; $i++) { $inv[$i] = [byte](($u16[$i] -bxor 0xFF)) }
    $bw.Write($inv)
    if ($null -ne $waveBytes) {
        $bw.Write([int32]$waveBytes.Length)
        $bw.Write($waveBytes)
    }
}

# ============================== parse input ==============================
$bytes = [System.IO.File]::ReadAllBytes($In)
$size  = $bytes.Length
$pos   = 0

$hdrId = [BitConverter]::ToInt32($bytes, $pos); $pos += 4
if ($hdrId -ne 0x43534620) { throw "Not a .csf file: bad header id 0x{0:X8} in '{1}'" -f $hdrId, $In }
$version    = [BitConverter]::ToInt32($bytes, $pos); $pos += 4
$numLabels  = [BitConverter]::ToInt32($bytes, $pos); $pos += 4
$numStrings = [BitConverter]::ToInt32($bytes, $pos); $pos += 4
$skip       = [BitConverter]::ToInt32($bytes, $pos); $pos += 4
$langid     = [BitConverter]::ToInt32($bytes, $pos); $pos += 4

$recs       = New-Object System.Collections.Generic.List[object]
$labelIndex = [System.Collections.Generic.Dictionary[string,int]]::new([System.StringComparer]::Ordinal)
$actualLabels  = 0
$actualStrings = 0

while ($pos -lt $size) {
    $recStart = $pos
    $recId = [BitConverter]::ToInt32($bytes, $pos); $pos += 4
    if ($recId -ne 0x4C424C20) {
        throw "Unexpected record id 0x{0:X8} at offset {1} (expected 0x4C424C20 for a LABEL record)" -f $recId, $recStart
    }
    $nStrings = [BitConverter]::ToInt32($bytes, $pos); $pos += 4
    $labelLen = [BitConverter]::ToInt32($bytes, $pos); $pos += 4
    if ($labelLen -lt 0 -or $pos + $labelLen -gt $size) {
        throw "Bad label length {0} at offset {1}" -f $labelLen, $recStart
    }
    $label = [System.Text.Encoding]::ASCII.GetString($bytes, $pos, $labelLen)
    if ($labelIndex.ContainsKey($label)) {
        throw "Duplicate label '{0}' in input (offset {1})" -f $label, $recStart
    }
    $pos += $labelLen

    $firstStrStart = $pos
    $firstStrId  = 0
    $firstText   = $null
    $waveStart   = 0
    $waveLen     = 0
    for ($k = 0; $k -lt $nStrings; $k++) {
        $strStart = $pos
        $strId = [BitConverter]::ToInt32($bytes, $pos); $pos += 4
        if ($strId -ne 0x53545220 -and $strId -ne 0x53545257) {
            throw "Bad string id 0x{0:X8} for label '{1}' at offset {2}" -f $strId, $label, $strStart
        }
        $sLen = [BitConverter]::ToInt32($bytes, $pos); $pos += 4
        if ($sLen -lt 0 -or $pos + $sLen * 2 -gt $size) {
            throw "Bad string length {0} for label '{1}' at offset {2}" -f $sLen, $label, $strStart
        }
        if ($k -eq 0) {
            $raw = New-Object byte[] ($sLen * 2)
            [System.Array]::Copy($bytes, $pos, $raw, 0, $sLen * 2)
            $firstStrId = $strId
            $firstText  = [System.Text.Encoding]::Unicode.GetString([byte[]](Invert-Bytes $raw))
        }
        $pos += $sLen * 2
        if ($strId -eq 0x53545257) {
            if ($k -eq 0) { $waveStart = $pos }
            $wLen = [BitConverter]::ToInt32($bytes, $pos); $pos += 4
            if ($wLen -lt 0 -or $pos + $wLen -gt $size) {
                throw "Bad wave length {0} for label '{1}' at offset {2}" -f $wLen, $label, $pos
            }
            if ($k -eq 0) { $waveLen = $wLen }
            $pos += $wLen
        }
        $actualStrings++
    }
    $firstStrEnd = $pos
    $recEnd      = $pos

    $labelIndex[$label] = $recs.Count
    [void]$recs.Add([pscustomobject]@{
        Label         = $label
        NumStrings    = $nStrings
        RecStart      = $recStart
        FirstStrStart = $firstStrStart
        FirstStrEnd   = $firstStrEnd
        RecEnd        = $recEnd
        FirstStrId    = $firstStrId
        FirstText     = $firstText
        WaveStart     = $waveStart
        WaveLen       = $waveLen
    })
    $actualLabels++
}

if ($pos -ne $size) { throw "Internal error: parse position {0} != filesize {1}" -f $pos, $size }
if ($actualLabels -ne $numLabels)   { Write-Warning "label count mismatch: header={0} actual={1}" -f $numLabels, $actualLabels }
if ($actualStrings -ne $numStrings) { Write-Warning "string count mismatch: header={0} actual={1}" -f $numStrings, $actualStrings }

# ============================== read pairs TSV ==============================
$lines = [System.IO.File]::ReadAllLines($PairsFile, [System.Text.Encoding]::UTF8)
$pairs = New-Object System.Collections.Generic.List[object]
foreach ($line in $lines) {
    if ([string]::IsNullOrWhiteSpace($line)) { continue }
    $tab = $line.IndexOf([char]9)
    if ($tab -le 0) { throw "Malformed TSV line (need label<TAB>text): '$line'" }
    $pl = $line.Substring(0, $tab)
    $pt = $line.Substring($tab + 1)
    $lb = [System.Text.Encoding]::ASCII.GetBytes($pl)
    if ($lb.Length -ne $pl.Length) { throw "Label '{0}' is not pure ASCII" -f $pl }
    [void]$pairs.Add([pscustomobject]@{ Label = $pl; LabelBytes = $lb; Text = $pt })
}

# ============================== apply replacements / additions ==============================
$additions  = New-Object System.Collections.Generic.List[object]
$addedDict  = [System.Collections.Generic.Dictionary[string,int]]::new([System.StringComparer]::Ordinal)
$replaced   = New-Object System.Collections.Generic.List[string]
$replacedCount = 0

foreach ($p in $pairs) {
    if ($labelIndex.ContainsKey($p.Label)) {
        $r = $recs[$labelIndex[$p.Label]]
        if ($null -eq $r.FirstText) {
            throw "Label '{0}' exists in the table but has no first string to replace" -f $p.Label
        }
        $r | Add-Member -NotePropertyName NewText -NotePropertyValue $p.Text -Force
        $replaced.Add($p.Label)
        $replacedCount++
    }
    elseif ($addedDict.ContainsKey($p.Label)) {
        $additions[$addedDict[$p.Label]].Text = $p.Text
        Write-Warning "Duplicate label '{0}' in pairs file; keeping one addition (last text wins)" -f $p.Label
    }
    else {
        $addedDict[$p.Label] = $additions.Count
        [void]$additions.Add($p)
    }
}
$addCount = $additions.Count

# ============================== write output ==============================
$outDir = Split-Path -Parent $Out
if ($outDir -and -not (Test-Path $outDir)) { New-Item -ItemType Directory -Path $outDir -Force | Out-Null }

$ms = New-Object System.IO.MemoryStream
$bw = New-Object System.IO.BinaryWriter($ms)
$bw.Write([int32]0x43534620)
$bw.Write([int32]$version)
$bw.Write([int32]($numLabels + $addCount))
$bw.Write([int32]($numStrings + $addCount))
$bw.Write([int32]$skip)
$bw.Write([int32]$langid)

foreach ($r in $recs) {
    $replacing = $r.PSObject.Properties['NewText'] -ne $null
    if (-not $replacing) {
        # unchanged: copy the whole record verbatim
        $chunk = New-Object byte[] ($r.RecEnd - $r.RecStart)
        [System.Array]::Copy($bytes, $r.RecStart, $chunk, 0, $chunk.Length)
        $bw.Write($chunk)
        continue
    }
    # label header (record id + num_strings + label) verbatim
    $head = New-Object byte[] ($r.FirstStrStart - $r.RecStart)
    [System.Array]::Copy($bytes, $r.RecStart, $head, 0, $head.Length)
    $bw.Write($head)
    # first string record with the NEW text (same id, same wave filename if any)
    $waveBytes = $null
    if ($r.FirstStrId -eq 0x53545257) {
        $waveBytes = New-Object byte[] $r.WaveLen
        if ($r.WaveLen -gt 0) { [System.Array]::Copy($bytes, $r.WaveStart, $waveBytes, 0, $r.WaveLen) }
    }
    Write-StringRecord $bw $r.FirstStrId $r.NewText $waveBytes
    # any extra string records verbatim
    $tailLen = $r.RecEnd - $r.FirstStrEnd
    if ($tailLen -gt 0) {
        $tail = New-Object byte[] $tailLen
        [System.Array]::Copy($bytes, $r.FirstStrEnd, $tail, 0, $tailLen)
        $bw.Write($tail)
    }
}

foreach ($a in $additions) {
    $bw.Write([int32]0x4C424C20)   # LABEL id
    $bw.Write([int32]1)            # num_strings
    $bw.Write([int32]$a.LabelBytes.Length)
    $bw.Write($a.LabelBytes)
    Write-StringRecord $bw 0x53545220 $a.Text $null
}
$bw.Flush()
[System.IO.File]::WriteAllBytes($Out, $ms.ToArray())

# ============================== report ==============================
Write-Output ("CsfEdit: {0}" -f $In)
Write-Output ("  original: {0} labels, {1} string records (header: labels={2} strings={3})" -f $actualLabels, $actualStrings, $numLabels, $numStrings)
Write-Output ("  pairs file: {0} rows" -f $pairs.Count)
Write-Output ("  replaced in place: {0}" -f $replacedCount)
foreach ($l in $replaced) { Write-Output ("    - {0}" -f $l) }
Write-Output ("  appended as new labels: {0}" -f $addCount)
foreach ($a in $additions) { Write-Output ("    + {0}" -f $a.Label) }
Write-Output ("  output: {0} ({1} bytes)" -f $Out, (Get-Item $Out).Length)
