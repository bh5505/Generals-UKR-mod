$f = 'C:\Users\libby\Default Project\mod\work\Art\W3D\Models.txt'
$lines = Get-Content $f
"total lines: $($lines.Count)"
$i = 0
foreach ($l in $lines) {
  $i++
  $t = $l.Trim()
  if ($t -match 'barrack|radar') { "L$($i): $t" }
}
'--- first 15 non-comment lines:'
$c = 0
foreach ($l in $lines) {
  $t = $l.Trim()
  if ($t -ne '' -and -not $t.StartsWith(';') -and -not $t.StartsWith('#')) {
    $c++
    if ($c -le 15) { "  $t" }
    if ($c -gt 15) { break }
  }
}
