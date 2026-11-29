# analyse-wav.ps1 -- measure any WAV with the project's own analyser.
# Reuses the C# from a generator by extracting the $cs here-string, so a file is
# measured by the SAME code that would gate it. No re-implementation, no drift.
#
# Why this exists: the mix-balance gate lives inside gen-ukr-music*.ps1 and only
# ever measures the file it just wrote. A reviewer needs to point it at an
# arbitrary WAV (a shipped asset, an extracted pack entry, a previous render) and
# get the identical verdict.
#
# Usage: powershell -File analyse-wav.ps1 -Src gen.ps1 -Path a.wav[,b.wav]
param(
  [Parameter(Mandatory=$true)][string]$Src,
  [string[]]$Path = @(),
  [switch]$SelfTest
)
$ErrorActionPreference = 'Stop'

$txt = [IO.File]::ReadAllText((Resolve-Path $Src).Path)
$q = [string][char]39
$open  = [char]36 + 'cs = @' + $q                       # $cs = @'
$close = [string][char]13 + [string][char]10 + $q + '@' # newline + '@
$closeLF = [string][char]10 + $q + '@'
$i = $txt.IndexOf($open)
if ($i -lt 0) { throw "analyse-wav: no '$open' in $Src" }
$i += $open.Length
$j = $txt.IndexOf($close, $i)
if ($j -lt 0) { $j = $txt.IndexOf($closeLF, $i) }
if ($j -lt 0) { throw "analyse-wav: unterminated here-string in $Src" }
$cs = $txt.Substring($i, $j - $i)
if ($cs.Length -lt 2000) { throw "analyse-wav: extracted class is only $($cs.Length) chars -- refusing" }

Add-Type -TypeDefinition $cs -Language CSharp

# Array CLI args arrive comma-JOINED on this build (AGENTS.md trap), so split
# them back out and drop empties. Without this the whole list is one bogus path.
$Path = @($Path | ForEach-Object { $_ -split ',' } | ForEach-Object { $_.Trim() } | Where-Object { $_ -ne '' })

function Report($p) {
  $full = (Resolve-Path $p).Path
  "FILE   : $full"
  "  bytes: $((Get-Item $full).Length)"
  "  " + [UkrMusic]::Analyse($full)
  $bad = [UkrMusic]::WhyBad($full)
  $mud = [UkrMusic]::WhyMuddy($full)
  $q   = [UkrMusic]::WhyQuietOpening($full)
  "  silence/DC     : " + $(if ($bad -eq '') { 'PASS' } else { "FAIL ($bad)" })
  "  mix-balance    : " + $(if ($mud -eq '') { 'PASS' } else { "FAIL ($mud)" })
  "  opening-level  : " + $(if ($q -eq '') { 'PASS' } else { "FAIL ($q)" })
  ""
}

if ($SelfTest) {
  # A pure-silence file must be rejected, and a pure tone accepted: proves the
  # analyser is actually running and not returning a default.
  $ok = $true
  $mkTone = { param($path, $amp)
    $n = 44100; $data = New-Object byte[] ($n * 4)
    for ($i = 0; $i -lt $n; $i++) {
      $v = [int]($amp * [math]::Sin(6.283185307179586 * 440.0 * $i / 44100.0))
      $b = [BitConverter]::GetBytes([Int16]$v)
      $data[$i*4] = $b[0]; $data[$i*4+1] = $b[1]; $data[$i*4+2] = $b[0]; $data[$i*4+3] = $b[1]
    }
    $ms = New-Object System.IO.MemoryStream
    $bw = New-Object System.IO.BinaryWriter($ms)
    $bw.Write([char[]]'RIFF'); $bw.Write([uint32](36 + $data.Length))
    $bw.Write([char[]]'WAVE'); $bw.Write([char[]]'fmt '); $bw.Write([uint32]16)
    $bw.Write([uint16]1); $bw.Write([uint16]2); $bw.Write([uint32]44100)
    $bw.Write([uint32]176400); $bw.Write([uint16]4); $bw.Write([uint16]16)
    $bw.Write([char[]]'data'); $bw.Write([uint32]$data.Length); $bw.Write($data)
    $bw.Flush(); [System.IO.File]::WriteAllBytes($path, $ms.ToArray()); $bw.Close(); $ms.Close()
  }
  $fs = Join-Path $env:TEMP 'aw-silence.wav'
  $ft = Join-Path $env:TEMP 'aw-tone.wav'
  & $mkTone $fs 0
  & $mkTone $ft 12000
  if ([UkrMusic]::WhyBad($fs) -eq 'peak-too-low') { '  PASS A: silence rejected' } else { '  FAIL A'; $ok = $false }
  if ([UkrMusic]::WhyBad($ft) -eq '') { '  PASS B: tone accepted' } else { '  FAIL B'; $ok = $false }
  Remove-Item $fs, $ft -Force -ErrorAction SilentlyContinue
  ''
  'SELFTEST: ' + $(if ($ok) { 'PASS' } else { 'FAIL' })
  exit $(if ($ok) { 0 } else { 1 })
}

foreach ($p in $Path) { Report $p }
'RESULT: MEASURED'
