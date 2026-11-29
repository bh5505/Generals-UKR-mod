Add-Type -AssemblyName System.Drawing
$ErrorActionPreference = 'Stop'
$src = 'C:\Users\libby\Default Project\mod\artwork\_sources\emblems'
Get-ChildItem $src -Filter '*.png' | ForEach-Object {
    $p = $_.FullName
    try {
        $bmp = [System.Drawing.Image]::FromFile($p)
        $w = $bmp.Width; $h = $bmp.Height
        $rect = New-Object System.Drawing.Rectangle 0,0,$w,$h
        $bmpData = $bmp.LockBits($rect, [System.Drawing.Imaging.ImageLockMode]::ReadOnly, [System.Drawing.Imaging.PixelFormat]::Format32bppArgb)
        $stride = $bmpData.Stride
        $opaque = 0
        for ($y = 0; $y -lt $h; $y++) {
            $row = [int]($y * $stride)
            for ($x = 0; $x -lt $w; $x++) {
                $a = [int][byte]$bmpData.Scan0[$row + $x*4 + 3]
                if ($a -gt 0) { $opaque++ }
            }
        }
        $samples = @()
        $pts = @(@(($w/2),($h/2)), @(($w/4),($h/2)), @(($w/2),($h/8)), @(($w/2),(($h*3)/4)))
        foreach ($pt in $pts) {
            $px = [Math]::Max(0,[Math]::Min($w-1,[int]$pt[0])); $py = [Math]::Max(0,[Math]::Min($h-1,[int]$pt[1]))
            $i = $py*$stride + $px*4
            $samples += ('({0},{1})=#{2:X2}{3:X2}{4:X2} a{5}' -f $px,$py,[int][byte]$bmpData.Scan0[$i+2],[int][byte]$bmpData.Scan0[$i+1],[int][byte]$bmpData.Scan0[$i],$bmpData.Scan0[$i+3])
        }
        $bmp.UnlockBits($bmpData)
        Write-Host ("{0}: {1}x{2} opaque={3:P1} | {4}" -f $_.Name, $w, $h, ($opaque/($w*$h)), ($samples -join ' '))
        $bmp.Dispose()
    } catch {
        Write-Host ("{0}: FAILED {1}" -f $_.Name, $_.Exception.Message)
    }
}
