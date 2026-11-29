$ErrorActionPreference='Stop'
$p='mod\work\review-ring\r6\W3DRenderLib-probe.cs'
Copy-Item 'tools\W3DRenderLib.cs' $p -Force
$c=[IO.File]::ReadAllText((Resolve-Path $p).Path)
$old = '                            double up = (w0 * uaz + w1 * ubz + w2 * ucz) * izp;'
$new = '                            double up = (w0 * uaz + w1 * ubz + w2 * ucz) * izp;`n                            if (s.Dbg == 2) { px[py * W * 4 + pxx * 4] = 255; }'
# simpler: instrument by writing raw uv*255 into a side channel only when Dbg==2
$c2 = $c -replace [regex]::Escape('if (s.DebugMode == 1)'), 'if (s.DebugMode == 2) { tr2 = Math.Min(255.0, Math.Abs(w0) * 255.0); tg2 = Math.Min(255.0, Math.Abs(w1) * 255.0); tb2 = Math.Min(255.0, Math.Abs(w2) * 255.0); } else if (s.DebugMode == 1)'
[IO.File]::WriteAllText((Resolve-Path $p).Path, $c2)
Write-Host "patched probe copy written"
