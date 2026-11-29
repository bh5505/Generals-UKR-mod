Add-Type -AssemblyName PresentationCore
$asm = [System.Windows.Media.PixelFormats].Assembly
$asm.GetTypes() | Where-Object { $_.Name -match 'ColorContext|ColorConvert|FormatConvertedBitmap' } | ForEach-Object {
  $ctors = ($_.GetConstructors() | ForEach-Object { ('(' + (($_.GetParameters() | ForEach-Object { $_.ParameterType.Name }) -join ', ') + ')') })
  "{0} :: {1}" -f $_.FullName, ($ctors -join ' | ')
}
