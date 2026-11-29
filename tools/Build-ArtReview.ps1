# Build-ArtReview.ps1 - decode the TGA sheets by hand (System.Drawing cannot read these),
# crop every cell to a PNG, and build one browsable page with the proposal SVGs beside them.
$ErrorActionPreference = 'Stop'
$root = 'C:\Users\libby\Default Project'
$outDir = Join-Path $root 'FOR REVIEW'
$work = Join-Path $outDir 'art'
New-Item -ItemType Directory -Path $work -Force | Out-Null
Add-Type -AssemblyName System.Drawing

function Read-Tga([string]$path) {
  $b = [System.IO.File]::ReadAllBytes($path)
  $w = [int]$b[12] + ([int]$b[13] -shl 8)
  $h = [int]$b[14] + ([int]$b[15] -shl 8)
  $bpp = [int]$b[16]; $desc = [int]$b[17]
  $originTop = [bool]($desc -band 0x20)
  $off = 18; if ($b[1] -ne 0) { $off += $b[0] * 4 }
  $div = [int]($bpp / 8)
  return @{ Bytes = $b; W = $w; H = $h; Div = $div; Off = $off; Top = $originTop }
}

function Save-Cell($tga, [int]$cx, [int]$cy, [int]$cw, [int]$ch, [int]$scale, [string]$outPath) {
  $w = $tga.W; $h = $tga.H; $div = $tga.Div; $off = $tga.Off; $b = $tga.Bytes
  $bmp = New-Object System.Drawing.Bitmap ($cw * $scale), ($ch * $scale)
  for ($y = 0; $y -lt $ch; $y++) {
    $sy = $cy + $y
    if ($sy -ge $h) { break }
    $fy = if ($tga.Top) { $sy } else { $h - 1 - $sy }
    for ($x = 0; $x -lt $cw; $x++) {
      $sx = $cx + $x
      if ($sx -ge $w) { break }
      $o = $off + ($fy * $w + $sx) * $div
      if ($o + 2 -ge $b.Length) { continue }
      $bl = $b[$o]; $gr = $b[$o+1]; $rd = $b[$o+2]
      $col = [System.Drawing.Color]::FromArgb(255, $rd, $gr, $bl)
      for ($dy = 0; $dy -lt $scale; $dy++) {
        for ($dx = 0; $dx -lt $scale; $dx++) {
          $bmp.SetPixel(($x * $scale + $dx), ($y * $scale + $dy), $col)
        }
      }
    }
  }
  $bmp.Save($outPath, [System.Drawing.Imaging.ImageFormat]::Png)
  $bmp.Dispose()
}

$sheets = @(
  @{ File='ukr_ui_cameos.tga';    W=60;  H=48; PX=62;  PY=50;  C=8; R=8; S=5; P='cameo'    },
  @{ File='ukr_ui_sci60.tga';     W=60;  H=48; PX=62;  PY=50;  C=8; R=4; S=5; P='science'  },
  @{ File='ukr_ui_upg60.tga';     W=60;  H=48; PX=62;  PY=50;  C=8; R=1; S=5; P='upgrade'  },
  @{ File='ukr_ui_portraits.tga'; W=120; H=96; PX=124; PY=100; C=6; R=7; S=3; P='portrait' }
)

$counts = @{}
foreach ($sh in $sheets) {
  $p = Join-Path $root ('mod\uk\Art\Textures\' + $sh.File)
  if (-not (Test-Path $p)) { "MISSING $($sh.File)"; continue }
  $tga = Read-Tga $p
  $dir = Join-Path $work $sh.P
  New-Item -ItemType Directory -Path $dir -Force | Out-Null
  Get-ChildItem $dir -Filter '*.png' -ErrorAction SilentlyContinue | Remove-Item -Force
  $n = 0
  for ($r = 0; $r -lt $sh.R; $r++) {
    for ($c = 0; $c -lt $sh.C; $c++) {
      $x = $c * $sh.PX; $y = $r * $sh.PY
      if ($x + $sh.W -gt $tga.W -or $y + $sh.H -gt $tga.H) { continue }
      Save-Cell $tga $x $y $sh.W $sh.H $sh.S (Join-Path $dir ("{0}_{1:D3}.png" -f $sh.P, $n))
      $n++
    }
  }
  $counts[$sh.P] = $n
  "{0,-24} {1}x{2} -> {3} cells" -f $sh.File, $tga.W, $tga.H, $n
}

function ImgGrid([string]$sub, [int]$px) {
  $dir = Join-Path $work $sub
  $files = Get-ChildItem $dir -Filter '*.png' -ErrorAction SilentlyContinue
  $sb = New-Object System.Text.StringBuilder
  [void]$sb.AppendLine("<div class='grid'>")
  foreach ($f in $files) {
    [void]$sb.AppendLine("<figure><img src='art/$sub/$($f.Name)' width='$px' alt=''><figcaption>$($f.BaseName)</figcaption></figure>")
  }
  [void]$sb.AppendLine('</div>')
  return $sb.ToString()
}

$svgBlock = New-Object System.Text.StringBuilder
[void]$svgBlock.AppendLine("<div class='grid refs'>")
foreach ($s in (Get-ChildItem (Join-Path $root 'proposal\art') -Filter '*.svg')) {
  $raw = [System.IO.File]::ReadAllText($s.FullName)
  $raw = $raw -replace '(?s)^.*?(<svg)', '$1'
  [void]$svgBlock.AppendLine("<figure class='ref'>$raw<figcaption>$($s.BaseName)</figcaption></figure>")
}
[void]$svgBlock.AppendLine('</div>')

$html = @"
<!DOCTYPE html>
<html lang="en"><head><meta charset="utf-8"><meta name="viewport" content="width=device-width, initial-scale=1">
<title>UkraineMod — Art Review</title>
<style>
  :root{--blue:#005BBB;--yellow:#FFD500;--muted:#7d8b9c;--bg:#0e1116;}
  *{box-sizing:border-box}
  body{margin:0;font:16px/1.5 -apple-system,"Segoe UI",Roboto,sans-serif;color:#e8edf3;background:var(--bg)}
  header{padding:26px 30px 20px;border-bottom:4px solid var(--yellow);background:linear-gradient(180deg,#0b1a2b,#132b46)}
  header h1{margin:0 0 8px;font-size:26px}
  header p{margin:0;max-width:920px;color:#b9c6d6;font-size:14.5px}
  .flag{display:inline-block;width:34px;height:22px;vertical-align:-3px;margin-right:10px;border:1px solid #ffffff33;background:linear-gradient(180deg,var(--blue) 50%,var(--yellow) 50%)}
  main{max-width:1400px;margin:0 auto;padding:24px 20px 90px}
  h2{font-size:19px;margin:36px 0 6px;padding-bottom:8px;border-bottom:1px solid #24303f}
  h2 span{font-weight:400;color:var(--muted);font-size:14px;margin-left:10px}
  p.note{color:#9fb0c4;font-size:14.5px;margin:8px 0 16px}
  .grid{display:flex;flex-wrap:wrap;gap:12px}
  .refs{gap:20px}
  figure{margin:0;background:#151b23;border:1px solid #24303f;border-radius:10px;padding:8px}
  figure.ref{border:2px solid var(--yellow);padding:12px}
  figure.ref svg{width:200px;height:auto;display:block}
  figure img{display:block;border-radius:3px;image-rendering:pixelated}
  figcaption{font-size:10.5px;color:var(--muted);margin-top:5px;text-align:center;font-family:ui-monospace,monospace}
  .warn{background:#3a2418;border-left:4px solid #d08a3a;padding:14px 18px;border-radius:8px;margin:18px 0;color:#f0d9bf;font-size:14.5px}
</style></head><body>
<header><h1><span class="flag"></span>UkraineMod — Art Review</h1>
<p>The four reference stencils from the original proposal, then the cells that are in the shipped texture sheets right now, blown up so you can see the pixels. Judge with your eyes.</p></header>
<main>
<div class="warn"><strong>Note:</strong> these sheets were built at 10:58 today. The copy in your game is from 09:46 and shows the previous art, so what's on your screen is the older set. Nothing here is deployed yet.</div>
<h2>1. The reference <span>proposal/art/*.svg — the ones you called "infinitely better"</span></h2>
$($svgBlock.ToString())
<h2>2. Build-bar cameos <span>$(if($counts['cameo']){$counts['cameo']}else{0}) cells, 60×48 at 5×</span></h2>
$(ImgGrid 'cameo' 170)
<h2>3. Science purchase icons <span>$(if($counts['science']){$counts['science']}else{0}) cells</span></h2>
$(ImgGrid 'science' 170)
<h2>4. Upgrade icons <span>$(if($counts['upgrade']){$counts['upgrade']}else{0}) cells</span></h2>
$(ImgGrid 'upgrade' 170)
<h2>5. Unit portraits <span>$(if($counts['portrait']){$counts['portrait']}else{0}) cells, 120×96 at 3×</span></h2>
$(ImgGrid 'portrait' 230)
</main></body></html>
"@

$outFile = Join-Path $outDir 'art-review.html'
[System.IO.File]::WriteAllText($outFile, $html, [System.Text.UTF8Encoding]::new($false))
'wrote: ' + $outFile
$counts.GetEnumerator() | ForEach-Object { '   ' + $_.Key + ': ' + $_.Value + ' cells' }
