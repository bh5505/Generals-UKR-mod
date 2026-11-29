$inizzh = 'C:\Users\libby\Default Project\mod\work\inizzh'
$files = Get-ChildItem $inizzh -Recurse -Filter *.ini
"=== total 'BarracksF' refs in base INIs:"
$cnt = (Select-String -Path $files.FullName -Pattern 'BarracksF').Count
"count = $cnt"
"=== objects owning bare-UBBARRACKS Model refs (first hit per file):"
foreach ($f in $files) {
  $lines = Get-Content $f.FullName
  $hits = Select-String -Path $f.FullName -Pattern '^\s*Model\s*=\s*UBBARRACKS\s*$'
  if ($hits -and $hits.Count -gt 0) {
    $h = $hits[0]
    $idx = $h.LineNumber - 1
    $blk = @()
    for ($i = $idx; $i -lt [Math]::Min($idx + 60, $lines.Count) -and $blk.Count -lt 3; $i++) {
      if ($lines[$i] -match '^\s*(Type|ConditionState)\s*=\s*(\S+)') { $blk += $lines[$i].Trim() }
    }
    "{0} L{1}: {2}" -f $f.Name, $h.LineNumber, ($blk -join ' | ')
  }
}
