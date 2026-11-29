# A19-FixMd2.ps1 - final residual mojibake pass on CHROME-PASS.md.
$ErrorActionPreference = 'Stop'
$p = 'C:\Users\libby\Default Project\mod\work\ui\CHROME-PASS.md'
$c = [System.IO.File]::ReadAllText($p, [System.Text.Encoding]::UTF8)
$ar = [string][char]0x2192
$c = $c.Replace('`IniSanity` PASS ? `CheckDuplicates` PASS. Numeric verify', ('`IniSanity` PASS ' + $ar + ' `CheckDuplicates` PASS. Numeric verify'))
$c = $c.Replace('**60', '**60')  # no-op guard
[System.IO.File]::WriteAllText($p, $c, (New-Object System.Text.UTF8Encoding($false)))
Write-Host done
