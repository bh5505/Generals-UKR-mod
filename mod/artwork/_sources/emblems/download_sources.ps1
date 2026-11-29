Add-Type -AssemblyName System.Net.Http
$ErrorActionPreference = 'Stop'
$src = 'C:\Users\libby\Default Project\mod\artwork\_sources\emblems'
$ua = 'GeneralsModArtBot/1.0 (emblem art production; contact: mod-team)'

function Download-File([string]$url, [string]$dest) {
    $req = [System.Net.HttpWebRequest]::Create($url)
    $req.UserAgent = $ua
    $req.Timeout = 60000
    $resp = $req.GetResponse()
    $in = $resp.GetResponseStream()
    $fs = [System.IO.File]::Open($dest, [System.IO.FileMode]::Create)
    $buf = New-Object byte[] 65536
    $read = 0
    while (($read = $in.Read($buf, 0, $buf.Length)) -gt 0) { $fs.Write($buf, 0, $read) }
    $fs.Close(); $in.Close(); $resp.Close()
    Write-Host ("saved {0}  ({1} bytes)" -f (Split-Path $dest -Leaf), ((Get-Item $dest).Length))
}

# Primary: standalone trident (SVG rendered to PNG at 1024px wide)
Download-File 'https://upload.wikimedia.org/wikipedia/commons/thumb/a/ae/Tryzub.svg/1024px-Tryzub.svg.png' ($src + '\tryzub_wm_1024.png')
# Backup 1: official lesser coat of arms (yellow trident on blue shield)
Download-File 'https://upload.wikimedia.org/wikipedia/commons/thumb/9/95/Lesser_Coat_of_Arms_of_Ukraine.svg/1024px-Lesser_Coat_of_Arms_of_Ukraine.svg.png' ($src + '\lesser_coa_wm_1024.png')
# Backup 2: raster trident PNG
Download-File 'https://upload.wikimedia.org/wikipedia/commons/thumb/f/fc/Tryz.png/1024px-Tryz.png' ($src + '\tryz_wm_1024.png')
Write-Host 'downloads complete'
