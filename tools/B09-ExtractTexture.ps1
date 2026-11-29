# B09-ExtractTexture.ps1 - extract named Art\Textures entries from the two retail
# texture archives (Generals\Textures.big + ZH\TexturesZH.big), byte-identical.
param(
  [Parameter(Mandatory=$true)][string[]]$Names,   # without extension, e.g. 'avraptor'
  [string]$OutDir = 'C:\Users\libby\Default Project\mod\work\baseart\Art\Textures'
)
$ErrorActionPreference = 'Stop'
$archives = @(
  'C:\Program Files\EA Games\Command and Conquer Generals Zero Hour\Command and Conquer Generals\Textures.big',
  'C:\Program Files\EA Games\Command and Conquer Generals Zero Hour\Command and Conquer Generals Zero Hour\TexturesZH.big'
)
New-Item -ItemType Directory -Force $OutDir | Out-Null

function ReadBigIndex([string]$path) {
  $fs = [System.IO.File]::OpenRead($path)
  $br = New-Object System.IO.BinaryReader($fs)
  [void]$br.ReadInt32()          # magic
  $n = $br.ReadInt32()           # entry count
  $entries = @()
  for ($i = 0; $i -lt $n; $i++) {
    $off = $br.ReadInt32(); $size = $br.ReadInt32()
    $nameLen = [int]$br.ReadByte()
    $name = [System.Text.Encoding]::ASCII.GetString($br.ReadBytes($nameLen))
    $entries += @{ Name = $name; Off = $off; Size = $size }
  }
  return @{ Fs = $fs; Br = $br; Entries = $entries }
}

$idx = @()
foreach ($a in $archives) { $idx += @{ Path = $a; Big = (ReadBigIndex $a) } }

foreach ($name in $Names) {
  $hit = $null
  foreach ($ix in $idx) {
    foreach ($e in $ix.Big.Entries) {
      if ($e.Name -match ('/' + [regex]::Escape($name) + '\.(tga|dds)$')) { $hit = @{ E = $e; Ix = $ix }; break }
    }
    if ($hit) { break }
  }
  if (-not $hit) { Write-Host ("{0,-24} *** NOT FOUND ***" -f $name); continue }
  $ix = $hit.Ix; $e = $hit.E
  $ix.Big.Fs.Position = $e.Off
  $bytes = $ix.Big.Br.ReadBytes($e.Size)
  $out = Join-Path $OutDir $e.Name -ErrorAction SilentlyContinue
  $out = Join-Path $OutDir (($e.Name -split '/')[-1])
  [System.IO.File]::WriteAllBytes($out, $bytes)
  '{0,-24} <- {1} ({2} bytes)' -f (($e.Name -split '/')[-1]), (Split-Path $ix.Path -Leaf), $e.Size
}
foreach ($ix in $idx) { $ix.Big.Fs.Close() }
