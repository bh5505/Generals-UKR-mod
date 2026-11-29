# Pack-FinalArt.ps1 - pack Grok's FINAL_ART_PACK into the shipped sheets.
# Unlike earlier rounds this one is authoritative: every cell it provides wins, regardless of
# colour count, because the user explicitly said "use these".
$ErrorActionPreference = 'Stop'
$root = 'C:\Users\libby\Default Project'
$stage = Join-Path $root 'mod\work\art\grok-final'
$texDir = Join-Path $root 'mod\uk\Art\Textures'
$bkDir = Join-Path $root 'mod\work\art\backup-final-art'
New-Item -ItemType Directory -Path $bkDir -Force | Out-Null
Add-Type -AssemblyName System.Drawing

# measure the delivery first
$mrow = @()
foreach ($f in (Get-ChildItem $stage -Filter '*.png')) {
  $bmp = [System.Drawing.Bitmap]::FromFile($f.FullName)
  $set = New-Object 'System.Collections.Generic.HashSet[int]'
  $sx = [Math]::Max(1, [int]($bmp.Width / 50)); $sy = [Math]::Max(1, [int]($bmp.Height / 40))
  for ($y=0; $y -lt $bmp.Height; $y += $sy) { for ($x=0; $x -lt $bmp.Width; $x += $sx) {
    $c = $bmp.GetPixel($x,$y); [void]$set.Add(($c.R -shl 16) -bor ($c.G -shl 8) -bor $c.B) } }
  $mrow += [pscustomobject]@{ Name=$f.BaseName; W=$bmp.Width; H=$bmp.Height; Colours=$set.Count; KB=[math]::Round($f.Length/1024,1) }
  $bmp.Dispose()
}
$mrow | Export-Csv (Join-Path $stage '_measure.csv') -NoTypeInformation
$rich = $mrow | Where-Object { $_.Colours -ge 40 }
"delivery: $($mrow.Count) files, $($rich.Count) with >=40 colours"
"   avg colours: " + [math]::Round((($mrow | Measure-Object Colours -Average).Average),0)

$measure = @{}
foreach ($r in $mrow) { $measure[$r.Name] = $r }

# ---- MappedImage inventory ----
$hc = Join-Path $root 'mod\uk\Data\INI\MappedImages\HandCreated\UkraineMappedImages.INI'
$lines = [System.IO.File]::ReadAllLines($hc, [System.Text.Encoding]::UTF8)
$imgs=@(); $cur=$null
for ($i=0;$i -lt $lines.Count;$i++){
  if ($lines[$i] -match '^\s*MappedImage\s+(\S+)'){$cur=@{Name=$matches[1];Tex='';L=0;T=0;R=0;B=0};continue}
  if($cur){
    if($lines[$i] -match '^\s*Texture\s*=\s*(\S+)'){$cur.Tex=$matches[1]}
    if($lines[$i] -match '^\s*Coords\s*=\s*Left:(-?\d+)\s+Top:(-?\d+)\s+Right:(-?\d+)\s+Bottom:(-?\d+)'){$cur.L=[int]$matches[1];$cur.T=[int]$matches[2];$cur.R=[int]$matches[3];$cur.B=[int]$matches[4]}
    if($lines[$i] -match '^\s*End\s*$'){$imgs+=$cur;$cur=$null}}}

function Read-Sheet([string]$path) {
  $b = [System.IO.File]::ReadAllBytes($path)
  $w = [int]$b[12]+([int]$b[13]-shl 8); $h = [int]$b[14]+([int]$b[15]-shl 8)
  $bpp = [int]$b[16]; $top = [bool]($b[17] -band 0x20)
  $off = 18; if ($b[1] -ne 0) { $off += $b[0]*4 }
  $div = [int]($bpp/8)
  $bmp = New-Object System.Drawing.Bitmap $w, $h
  for ($y=0; $y -lt $h; $y++) {
    $sy = if ($top) { $y } else { $h-1-$y }
    for ($x=0; $x -lt $w; $x++) {
      $o = $off + ($sy*$w + $x)*$div
      if ($o+2 -ge $b.Length) { continue }
      $bmp.SetPixel($x,$y,[System.Drawing.Color]::FromArgb(255,$b[$o+2],$b[$o+1],$b[$o]))
    }
  }
  return @{ Bmp=$bmp; W=$w; H=$h; Bpp=$bpp }
}
function Write-Sheet($sheet,[string]$path) {
  $w=$sheet.W; $h=$sheet.H; $div=[int]($sheet.Bpp/8)
  $hdr = New-Object byte[] 18; $hdr[2]=2
  $hdr[12]=$w -band 0xFF; $hdr[13]=($w -shr 8) -band 0xFF
  $hdr[14]=$h -band 0xFF; $hdr[15]=($h -shr 8) -band 0xFF
  $hdr[16]=$sheet.Bpp; $hdr[17]=0x20
  $out = New-Object System.Collections.Generic.List[byte]
  foreach ($x in $hdr) { $out.Add($x) }
  for ($y=0; $y -lt $h; $y++) { for ($x=0;$x -lt $w;$x++) {
    $c = $sheet.Bmp.GetPixel($x,$y)
    $out.Add($c.B); $out.Add($c.G); $out.Add($c.R)
    if ($div -eq 4) { $out.Add(255) } } }
  [System.IO.File]::WriteAllBytes($path, $out.ToArray())
}

$sheets = @{}
$placed = 0; $sizeMismatch = 0; $noSource = 0
foreach ($im in $imgs) {
  if ($im.Tex -notmatch '\.tga$') { continue }
  $src = Join-Path $stage ($im.Name + '.png')
  if (-not (Test-Path $src)) { $noSource++; continue }
  $m = $measure[$im.Name]
  $cw = $im.R - $im.L; $ch = $im.B - $im.T
  if (-not $m -or [int]$m.W -ne $cw -or [int]$m.H -ne $ch) { $sizeMismatch++; continue }
  if (-not $sheets.ContainsKey($im.Tex)) {
    $p = Join-Path $texDir $im.Tex
    if (-not (Test-Path $p)) { continue }
    Copy-Item $p (Join-Path $bkDir $im.Tex) -Force -ErrorAction SilentlyContinue
    $sheets[$im.Tex] = Read-Sheet $p
  }
  $sh = $sheets[$im.Tex]
  if ($im.L -lt 0 -or $im.T -lt 0 -or $im.R -gt $sh.W -or $im.B -gt $sh.H) { continue }
  $gb = New-Object System.Drawing.Bitmap $cw, $ch
  $gg = [System.Drawing.Graphics]::FromImage($gb)
  $gi = [System.Drawing.Image]::FromFile($src)
  $gg.DrawImage($gi, (New-Object System.Drawing.Rectangle 0,0,$cw,$ch))
  $gg.Dispose(); $gi.Dispose()
  for ($y=0; $y -lt $ch; $y++) { for ($x=0; $x -lt $cw; $x++) { $sh.Bmp.SetPixel($im.L+$x,$im.T+$y,$gb.GetPixel($x,$y)) } }
  $gb.Dispose()
  $placed++
}
"`ncells placed: $placed   size mismatches: $sizeMismatch   no source png: $noSource"
foreach ($tex in $sheets.Keys) { Write-Sheet $sheets[$tex] (Join-Path $texDir $tex); "   wrote $tex" }
foreach ($s in $sheets.Values) { $s.Bmp.Dispose() }
'DONE'
