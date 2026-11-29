Add-Type -AssemblyName System.Drawing
$ErrorActionPreference = 'Stop'
$src = 'C:\Users\libby\Default Project\mod\artwork\_sources\emblems'
$ua = 'GeneralsModArtBot/1.0 (emblem art production; contact: mod-team)'

function Grab([string]$url, [string]$dest) {
    $req = [System.Net.HttpWebRequest]::Create($url)
    $req.UserAgent = $ua
    $req.Timeout = 60000
    try {
        $resp = $req.GetResponse()
        $code = [int]$resp.StatusCode
    } catch {
        Write-Host ("{0} -> HTTP ERROR {1}" -f $url, $_.Exception.Message)
        return
    }
    $in = $resp.GetResponseStream()
    $fs = [System.IO.File]::Open($dest, [System.IO.FileMode]::Create)
    $buf = New-Object byte[] 65536
    $read = 0
    while (($read = $in.Read($buf, 0, $buf.Length)) -gt 0) { $fs.Write($buf, 0, $read) }
    $fs.Close(); $in.Close(); $resp.Close()
    Write-Host ("{0} -> {1} ({2} bytes)" -f $url, (Split-Path $dest -Leaf), (Get-Item $dest).Length)
}

function Check-Png([string]$p) {
    if (-not (Test-Path $p)) { Write-Host "missing: $p"; return }
    $sig = [System.IO.File]::ReadAllBytes($p)[0..7]
    if ($sig[0] -ne 0x89 -or $sig[1] -ne 0x50) { Write-Host ("{0}: NOT A PNG (head: {1})" -f (Split-Path $p -Leaf), ([System.Text.Encoding]::ASCII.GetString([System.IO.File]::ReadAllBytes($p), 0, [Math]::Min(60,(Get-Item $p).Length)))); return }
    try {
        $bmp = [System.Drawing.Bitmap]::FromFile($p)
        $w = $bmp.Width; $h = $bmp.Height; $stride = 0
        $rect = New-Object System.Drawing.Rectangle 0,0,$w,$h
        $d = $bmp.LockBits($rect, [System.Drawing.Imaging.ImageLockMode]::ReadOnly, [System.Drawing.Imaging.PixelFormat]::Format32bppArgb)
        $stride = $d.Stride
        $maxA = 0; $nonZeroRgb = 0
        for ($y = 0; $y -lt $h; $y += 2) {
            $row = $y * $stride
            for ($x = 0; $x -lt $w; $x += 2) {
                $i = $row + $x*4
                $a = [int][byte]$d.Scan0[$i+3]
                if ($a -gt $maxA) { $maxA = $a }
                if (($d.Scan0[$i] -ne 0) -or ($d.Scan0[$i+1] -ne 0) -or ($d.Scan0[$i+2] -ne 0)) { $nonZeroRgb++ }
            }
        }
        $bmp.UnlockBits($d)
        $bmp.Dispose()
        Write-Host ("  {0}: {1}x{2} maxAlpha={3} nonzeroRgbSamples={4}" -f (Split-Path $p -Leaf), $w, $h, $maxA, $nonZeroRgb)
    } catch {
        Write-Host ("  {0}: decode FAILED: {1}" -f (Split-Path $p -Leaf), $_.Exception.Message)
    }
}

Grab 'https://thumb.wikimedia.org/wikipedia/commons/thumb/a/ae/Tryzub.svg/1024px-Tryzub.svg.png' ($src + '\tryzub_1024.png')
Grab 'https://thumb.wikimedia.org/wikipedia/commons/thumb/9/95/Lesser_Coat_of_Arms_of_Ukraine.svg/1024px-Lesser_Coat_of_Arms_of_Ukraine.svg.png' ($src + '\lesser_coa_1024.png')
Grab 'https://upload.wikimedia.org/wikipedia/commons/f/fc/Tryz.png' ($src + '\tryz_full.png')

Check-Png (Join-Path $src 'tryzub_1024.png')
Check-Png (Join-Path $src 'lesser_coa_1024.png')
Check-Png (Join-Path $src 'tryz_full.png')
Check-Png (Join-Path $src 'test2.png')
