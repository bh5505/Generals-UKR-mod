param([string]$RefDir, [string]$CmpDir)
$ErrorActionPreference = 'Stop'
$ref = Get-ChildItem $RefDir -Recurse -File
$bad = 0; $missing = 0
$prefix = $RefDir.TrimEnd('\') + '\'
foreach ($f in $ref) {
  $rel = $f.FullName.Substring($prefix.Length)
  $rt = Join-Path $CmpDir $rel
  if (-not (Test-Path -LiteralPath $rt)) { Write-Host "MISSING: $rel"; $missing++; continue }
  $h1 = (Get-FileHash $f.FullName -Algorithm SHA1).Hash
  $h2 = (Get-FileHash $rt -Algorithm SHA1).Hash
  if ($h1 -ne $h2) { Write-Host "DIFF: $rel"; $bad++ }
}
Write-Host ("Checked {0} files: {1} diffs, {2} missing" -f $ref.Count, $bad, $missing)
