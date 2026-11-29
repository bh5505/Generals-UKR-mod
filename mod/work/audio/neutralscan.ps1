# neutralscan.ps1 - list all AudioEvent *Select* and *Voice* names in base Voice.ini + SoundEffects.ini
$files = @(
  'C:\Users\libby\Default Project\mod\work\inizzh\Data\INI\SoundEffects.ini',
  'C:\Users\libby\Default Project\mod\work\inizzh\Data\INI\Voice.ini'
)
foreach ($f in $files) {
  $lines = Get-Content $f
  $leaf = Split-Path $f -Leaf
  $ev = $null; $ln = 0; $sounds = ''; $typ = ''
  for ($i = 0; $i -lt $lines.Count; $i++) {
    $l = $lines[$i]
    if ($l -match '^\s*AudioEvent\s+(\S+)') {
      if ($ev) { ($leaf, $ln, $ev, $sounds) -join "`t" }
      $ev = $Matches[1]; $ln = $i + 1; $sounds = ''; $typ = ''
      continue
    }
    if ($ev) {
      if ($l -match '^\s*Sounds\s*=\s*(.+)') { $sounds = $Matches[1].Trim() }
      if ($l -match '^\s*Type\s*=\s*(.+)') { $typ = $Matches[1].Trim() }
      if ($l -match '^\s*End\b') { ($leaf, $ln, $ev, $sounds) -join "`t"; $ev = $null }
    }
  }
}
