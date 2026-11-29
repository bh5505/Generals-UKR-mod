# Scan-FullDump.ps1 - stream the game's full-memory crash dump and pull out the error
# strings around known exception-context tokens.
param([Parameter(Mandatory=$true)][string]$Path,
      [string[]]$Patterns = @('Cannot find','not found','Unknown','Exception','Error','Ukr_','RequiredScience','GameEngine','Bad','Missing','invalid','Failed','corrupt','missing module','INICHUNK','INI:'))
$fs = [System.IO.File]::OpenRead($Path)
$chunkSize = 32MB
$overlap = 1MB
$buf = New-Object byte[] ($chunkSize + $overlap)
$found = New-Object System.Collections.Generic.HashSet[string]
$chunkN = 0
$fs.Read($buf, 0, $chunkSize + $overlap) | Out-Null
while ($true) {
  $text = [System.Text.Encoding]::ASCII.GetString($buf)
  foreach ($p in $Patterns) {
    foreach ($m in [regex]::Matches($text, [regex]::Escape($p))) {
      $s = [Math]::Max(0, $m.Index - 80)
      $len = [Math]::Min(240, $text.Length - $s)
      $ctx = $text.Substring($s, $len) -replace '[\x00-\x1F\x7F]', '.'
      $key = ($ctx -replace '\.+','.')
      if ($found.Add($key)) { '   [{0}] {1}' -f $p, $key }
    }
  }
  $chunkN++
  # slide: keep the last 'overlap' bytes
  [Array]::Copy($buf, $chunkSize, $buf, 0, $overlap)
  $n = $fs.Read($buf, $overlap, $chunkSize)
  if ($n -le 0) { break }
  if ($n -lt $chunkSize) { $fs.Close(); break }
}
$fs.Close()
"scanned $chunkN chunks"
