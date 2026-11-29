Add-Type -AssemblyName WindowsBase
Add-Type -AssemblyName PresentationCore
$t = [System.Windows.Media.Imaging.FormatConvertedBitmap]
$ctors = $t.GetConstructors()
foreach ($c in $ctors) {
    $ps = $c.GetParameters()
    $names = @()
    foreach ($p in $ps) { $names += $p.ParameterType.FullName }
    Write-Host ("ctor({0})" -f ($names -join ', '))
}
