# A19-WndSlots.ps1 - scan ControlBar.wnd for ButtonCommandN elements and their screen rects.
# The WND chunk format stores each window with a name followed by an AllMethods/Collapsed flag,
# then a screen-size rect (four INT32: x, y, width, height) and children. This scanner is
# heuristic: it finds ASCII 'ButtonCommandNN' occurrences and decodes the four ints that follow
# the name terminator, reporting plausible rect candidates.
$path = 'C:\Users\libby\Default Project\mod\work\wndzh\Window\ControlBar.wnd'
$bytes = [System.IO.File]::ReadAllBytes($path)
$text = [System.Text.Encoding]::ASCII.GetString($bytes)
for ($n = 1; $n -le 14; $n++) {
  $name = 'ButtonCommand{0}' -f $n
  $idx = $text.IndexOf($name)
  if ($idx -lt 0) { Write-Output ("{0}: NOT FOUND" -f $name); continue }
  # dump 96 bytes after the name as hex+ints
  $seg = $bytes[($idx + $name.Length)..($idx + $name.Length + 63)]
  $ints = @()
  for ($o = 0; $o -lt 64; $o += 4) {
    $v = $seg[$o] -bor ($seg[$o+1] -shl 8) -bor ($seg[$o+2] -shl 16) -bor ($seg[$o+3] -shl 24)
    $ints += $v
  }
  Write-Output ("{0}: ints {1}" -f $name, (($ints | ForEach-Object { $_ }) -join ','))
}
