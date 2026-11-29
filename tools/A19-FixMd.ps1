# A19-FixMd.ps1 - repair mojibake from Add-Content -Encoding ASCII (non-ASCII chars became ?).
$ErrorActionPreference = 'Stop'
$p = 'C:\Users\libby\Default Project\mod\work\ui\CHROME-PASS.md'
$c = [System.IO.File]::ReadAllText($p, [System.Text.Encoding]::Default)
$x = [string][char]0x00D7   # multiplication sign
$ar = [string][char]0x2192  # rightwards arrow
$pairs = @(
  @('512?512', ('512' + $x + '512')),
  @('60?214', ('60' + $x + '214')),
  @('128?256', ('128' + $x + '256')),
  @('48?418', ('48' + $x + '418')),
  @('60?56', ('60' + $x + '56')),
  @('128?64', ('128' + $x + '64')),
  @('39?27', ('39' + $x + '27')),
  @('53-54?13-16', ('53-54' + $x + '13-16')),
  @('~2? vertical', ('~2' + $x + ' vertical')),
  @('42 % opaque ? a bevelled', ('42 % opaque ' + $ar + ' a bevelled')),
  @('rgb(144,132,109) ? the', ('rgb(144,132,109) ' + $ar + ' the')),
  @('IMAGE: SATray ? IMAGE: UkrCB_Tray', ('IMAGE: SATray ' + $ar + ' IMAGE: UkrCB_Tray')),
  @('IMAGE: SUTraySmall ? IMAGE: UkrCB_TraySmall', ('IMAGE: SUTraySmall ' + $ar + ' IMAGE: UkrCB_TraySmall')),
  @('SATray ? IMAGE', ('SATray ' + $ar + ' IMAGE')),
  @('SUTraySmall ? IMAGE', ('SUTraySmall ' + $ar + ' IMAGE')),
  @('?11 ButtonParents', ($x + '11 ButtonParents')),
  @('passes) ? 11 ', ('passes) ' + $ar + ' 11 '))
)
foreach ($pr in $pairs) { $c = $c.Replace($pr[0], $pr[1]) }
[System.IO.File]::WriteAllText($p, $c, (New-Object System.Text.UTF8Encoding($false)))
Write-Host 'mojibake fixed'
