$p = "C:\Users\libby\Default Project\tools\ART-CBLogoFix.cs"
$c = Get-Content $p -Raw

$startMarker = "            Dictionary<int, int> h = new Dictionary<int, int>();"
$endMarker   = "            rowL[y] = 0.299 * rowR[y] + 0.587 * rowG[y] + 0.114 * rowB[y];"

$i = $c.IndexOf($startMarker)
$j = $c.IndexOf($endMarker)
if ($i -lt 0 -or $j -lt 0 -or $j -lt $i) { Write-Output "MARKERS NOT FOUND"; exit 1 }

$new = @"
            // The device is centred by design, so the outermost interior columns are plate.
            // Sampling those (instead of the row's modal colour) cannot be hijacked by the
            // star or by its cast shadow, both of which live in the middle of the row.
            List<int> lr = new List<int>(), lg = new List<int>(), lb = new List<int>();
            for (int x = ix0; x < ix0 + 3 && x <= ix1; x++)
            {
                int i = (y0 + y) * W + (x0 + x);
                lr.Add(R(i)); lg.Add(G(i)); lb.Add(B(i));
            }
            for (int x = Math.Max(ix0, ix1 - 2); x <= ix1; x++)
            {
                int i = (y0 + y) * W + (x0 + x);
                lr.Add(R(i)); lg.Add(G(i)); lb.Add(B(i));
            }
            rowR[y] = Med(lr); rowG[y] = Med(lg); rowB[y] = Med(lb);
"@

$c = $c.Substring(0, $i) + $new + $c.Substring($j)
Set-Content $p $c -Encoding ASCII
Write-Output "patched: row plate colours now come from the side columns"
