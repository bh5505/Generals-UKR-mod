<#
.SYNOPSIS
    Dumps labels from a C&C Generals / Zero Hour .csf game text file.

.DESCRIPTION
    Parses the CSF binary format (engine source: Core\GameEngine\Source\GameClient\GameText.cpp,
    parseCSF). All multi-byte integers are little-endian Int32.

    File layout:
      CSFHeader (24 bytes)
        Int32 id         = 0x43534620  (bytes 20 46 53 43)
        Int32 version    = 3
        Int32 num_labels
        Int32 num_strings
        Int32 skip       (= 0)
        Int32 langid     (= 0)

      followed by strictly sequential LABEL records until EOF:

      LABEL record
        Int32 id          = 0x4C424C20  (bytes 20 4C 42 4C)
        Int32 num_strings
        Int32 len         (bytes of label, no terminator)
        <len ASCII bytes> (the label)
        then num_strings STRING records

      STRING record
        Int32 id          = 0x53545220 (plain) or 0x53545257 (with wave)
        Int32 len         (UTF-16 character count)
        len*2 bytes of BIT-INVERTED UTF-16LE text (each 16-bit unit stored as ~char)
        if id == 0x53545257: Int32 len2 + len2 ASCII bytes (wave/speech filename)

    The engine reader uses only the FIRST string record of each label; this tool prints that
    one ("LABEL<TAB>text"). A label with zero string records prints an empty text.

.PARAMETER Path
    Path of the .csf file to dump.

.PARAMETER First
    Print only the first N labels, then stop parsing. 0 (default) = whole file.

.PARAMETER OutFile
    If set, write the dump to this file as UTF-8 (no BOM) instead of the console.

.EXAMPLE
    .\CsfDump.ps1 .\generals.csf -First 20

.EXAMPLE
    .\CsfDump.ps1 .\generals.csf -OutFile .\dump.txt -Verbose
#>
[CmdletBinding()]
param(
    [Parameter(Mandatory = $true, Position = 0)]
    [string]$Path,

    [int]$First = 0,

    [string]$OutFile = ''
)

$ErrorActionPreference = 'Stop'
try { [Console]::OutputEncoding = [System.Text.Encoding]::UTF8 } catch { }

function Invert-Bytes([byte[]]$raw) {
    # NOTE: the comma in `return ,$inv` is essential - without it PowerShell would
    # unroll the byte[] into the pipeline and the caller would re-collect it as
    # Object[], which .NET method binding then treats as a single object.
    $inv = New-Object byte[] $raw.Length
    for ($i = 0; $i -lt $raw.Length; $i++) { $inv[$i] = [byte](($raw[$i] -bxor 0xFF)) }
    return ,$inv
}

$bytes = [System.IO.File]::ReadAllBytes($Path)
$size  = $bytes.Length
$pos   = 0

# ---- header (24 bytes)
$hdrId = [BitConverter]::ToInt32($bytes, $pos); $pos += 4
if ($hdrId -ne 0x43534620) { throw "Not a .csf file: bad header id 0x{0:X8} in '{1}'" -f $hdrId, $Path }
$version    = [BitConverter]::ToInt32($bytes, $pos); $pos += 4
$numLabels  = [BitConverter]::ToInt32($bytes, $pos); $pos += 4
$numStrings = [BitConverter]::ToInt32($bytes, $pos); $pos += 4
$skip       = [BitConverter]::ToInt32($bytes, $pos); $pos += 4
$langid     = [BitConverter]::ToInt32($bytes, $pos); $pos += 4
Write-Verbose ("header: version={0} num_labels={1} num_strings={2} skip={3} langid={4} filesize={5}" -f $version, $numLabels, $numStrings, $skip, $langid, $size)

# ---- label records
$labelCount  = 0
$stringCount = 0

$sw = $null
if ($OutFile) {
    $dir = Split-Path -Parent $OutFile
    if ($dir -and -not (Test-Path $dir)) { New-Item -ItemType Directory -Path $dir -Force | Out-Null }
    $sw = New-Object System.IO.StreamWriter($OutFile, $false, (New-Object System.Text.UTF8Encoding($false)))
}

while ($pos -lt $size) {
    $recId = [BitConverter]::ToInt32($bytes, $pos); $pos += 4
    if ($recId -ne 0x4C424C20) {
        throw "Unexpected record id 0x{0:X8} at offset {1} (expected 0x4C424C20 for a LABEL record)" -f $recId, ($pos - 4)
    }
    $nStrings = [BitConverter]::ToInt32($bytes, $pos); $pos += 4
    $labelLen = [BitConverter]::ToInt32($bytes, $pos); $pos += 4
    if ($labelLen -lt 0 -or $pos + $labelLen -gt $size) {
        throw "Bad label length {0} at offset {1}" -f $labelLen, ($pos - 4)
    }
    $label = [System.Text.Encoding]::ASCII.GetString($bytes, $pos, $labelLen)
    $pos += $labelLen

    $text = ''
    for ($k = 0; $k -lt $nStrings; $k++) {
        $strId = [BitConverter]::ToInt32($bytes, $pos); $pos += 4
        if ($strId -ne 0x53545220 -and $strId -ne 0x53545257) {
            throw "Bad string id 0x{0:X8} for label '{1}'" -f $strId, $label
        }
        $sLen = [BitConverter]::ToInt32($bytes, $pos); $pos += 4
        if ($sLen -lt 0 -or $pos + $sLen * 2 -gt $size) {
            throw "Bad string length {0} for label '{1}'" -f $sLen, $label
        }
        $raw = New-Object byte[] ($sLen * 2)
        [System.Array]::Copy($bytes, $pos, $raw, 0, $sLen * 2)
        $pos += $sLen * 2
        if ($k -eq 0) {
            $text = [System.Text.Encoding]::Unicode.GetString([byte[]](Invert-Bytes $raw))
        }
        if ($strId -eq 0x53545257) {
            $wLen = [BitConverter]::ToInt32($bytes, $pos); $pos += 4
            if ($wLen -lt 0 -or $pos + $wLen -gt $size) {
                throw "Bad wave length {0} for label '{1}'" -f $wLen, $label
            }
            $pos += $wLen
        }
        $stringCount++
    }

    $labelCount++
    if ($First -eq 0 -or $labelCount -le $First) {
        $line = "{0}`t{1}" -f $label, $text
        if ($null -ne $sw) { $sw.WriteLine($line) } else { Write-Output $line }
    }
    if ($First -gt 0 -and $labelCount -ge $First) {
        Write-Verbose ("stopped after {0} labels (rest of file not parsed)" -f $labelCount)
        break
    }
}

if ($null -ne $sw) { $sw.Close() }

if ($First -eq 0) {
    if ($pos -ne $size) { throw "File did not end at a record boundary: parsed {0} of {1} bytes" -f $pos, $size }
    if ($labelCount -ne $numLabels)  { Write-Warning "label count mismatch: header={0} actual={1}" -f $numLabels, $labelCount }
    if ($stringCount -ne $numStrings) { Write-Warning "string count mismatch: header={0} actual={1}" -f $numStrings, $stringCount }
    Write-Verbose ("parsed: labels={0} strings={1} (header: labels={2} strings={3}) exactEnd=True" -f $labelCount, $stringCount, $numLabels, $numStrings)
}
else {
    Write-Verbose ("printed {0} labels" -f $labelCount)
}
