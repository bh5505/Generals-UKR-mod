Add-Type -AssemblyName System.Drawing
$asm = [System.Drawing.Bitmap].Assembly
$types = $asm.GetTypes() | Where-Object { $_.Name -match 'GraphicsPath|Graphics|Pen$' } | ForEach-Object { $_.FullName }
"types in $($asm.FullName):"
$types
'--- try via reflection:'
$t = $asm.GetType('System.Drawing.GraphicsPath')
if ($t) { 'found: ' + $t.FullName; $gp = [Activator]::CreateInstance($t); 'instantiated' } else { 'NOT in assembly' }
