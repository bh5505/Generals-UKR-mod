# A19-CsfScan.ps1 - resolve every label our INIs reference through the shipped CSF and flag
# retail GLA-flavored text. CSF keys are full labels ("CONTROLBAR:X", "OBJECT:X", ...).
$ErrorActionPreference = 'Stop'
$proj = 'C:\Users\libby\Default Project'
$csf = @{}
foreach ($ln in (Get-Content (Join-Path $proj 'mod\work\ui\csf-dump.txt'))) {
  $i = $ln.IndexOf("`t")
  if ($i -gt 0) { $csf[$ln.Substring(0, $i)] = $ln.Substring($i + 1) }
}
Write-Host ('csf labels loaded: ' + $csf.Count)
$glaPat = 'Scorpion|Toxin|Anthrax|Junk|Buggy|Hijacker|Terrorist|Rebel|Jarmen|Kassad|Thrax|Scud|Tunnel Network|Khan|Demolition|Stealth General|Palace|Black Market|Stinger|Worker|Barracks|Arms Dealer|Supply|Scarab'
$out = New-Object System.Collections.Generic.List[string]
foreach ($f in (Get-ChildItem (Join-Path $proj 'mod\uk\Data\INI') -Recurse -Filter '*.ini')) {
  foreach ($m in (Select-String -Path $f.FullName -Pattern '^\s*(TextLabel|DescriptLabel|DisplayName|ButtonName|ResearchSound|VoiceUnit)\s*=\s*(\S+)')) {
    $label = (($m.Matches[0].Groups[2].Value) -split ';')[0].Trim()
    if ($label -match '^(NoSound|DefaultEVAEvent|AllOthers|SovietEVAEvent|ChineseEVAEvent)') { continue }
    $v = '<NOT IN CSF>'
    if ($csf.ContainsKey($label)) { $v = $csf[$label] }
    elseif ($csf.ContainsKey(($label -replace '^([A-Z]+):', '$1:'))) { }
    if ($v -match $glaPat) {
      $out.Add(('{0}:{1}: {2} => {3}' -f (Split-Path -Leaf $f.Name), $m.Matches[0].Groups[1].Value, $label, $v))
    }
  }
}
Write-Host ('GLA-flavored label rows: ' + $out.Count)
$out | Select-Object -First 30
$out | Out-File (Join-Path $proj 'mod\work\ui\csf-gla-scan.tsv') -Encoding ASCII
