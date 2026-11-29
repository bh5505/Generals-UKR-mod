# A19-HoleFragment.ps1 - emit the exact old->new lines for the Hole base imagery
# (UkrPortrait_RebuildSite -> UkrShotB_Hole / UkrShotP_Hole) against the CURRENT
# Object\UkraineFaction.ini. Separate file from the shared fragment so concurrent
# writers never collide.
$ini = 'C:\Users\libby\Default Project\mod\uk\Data\INI\Object\UkraineFaction.ini'
$out = New-Object System.Collections.Generic[string]
$out = New-Object 'System.Collections.Generic.List[string]'
$out.Add('# A-19 hole-base fragment (game-captured) - apply to Object\UkraineFaction.ini')
$out.Add('# OLD lines are byte-exact from the live INI as of generation time.')
$out.Add('')
$btnDone = @{}; $prtDone = @{}
foreach ($ln in (Get-Content $ini)) {
  if ($ln -match '^(\s*ButtonImage\s*=\s*)UkrPortrait_RebuildSite(\s*(?:;.*)?)$') {
    if ($btnDone.ContainsKey($ln)) { continue }
    $btnDone[$ln] = $true
    $out.Add("OLD: $ln")
    $out.Add(("NEW: {0}UkrShotB_Hole{1}" -f $Matches[1], $Matches[2]))
    $out.Add('')
  }
  elseif ($ln -match '^(\s*SelectPortrait\s*=\s*)UkrPortrait_RebuildSite(\s*(?:;.*)?)$') {
    if ($prtDone.ContainsKey($ln)) { continue }
    $prtDone[$ln] = $true
    $out.Add("OLD: $ln")
    $out.Add(("NEW: {0}UkrShotP_Hole{1}" -f $Matches[1], $Matches[2]))
    $out.Add('')
  }
}
$out | Set-Content -Path 'C:\Users\libby\Default Project\mod\work\ui\A19-hole-fragment.txt' -Encoding ASCII
Write-Output ("hole fragment lines: {0} (btn refs: {1}, prt refs: {2})" -f $out.Count, $btnDone.Count, $prtDone.Count)
