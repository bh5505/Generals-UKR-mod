$p = "C:\Users\libby\Default Project\tools\ART-CBLogoFix.cs"
$c = Get-Content $p -Raw

$startMarker = "        // ---- 4. rebuild only the pixels the DEVICE covers"
$endMarker   = "        res.Rebuilt = rebuilt;"
$i = $c.IndexOf($startMarker)
$j = $c.IndexOf($endMarker)
if ($i -lt 0 -or $j -lt 0) { Write-Output "MARKERS NOT FOUND"; exit 1 }

$new = @"
        // ---- 4. rebuild the plate under the DEVICE ONLY.
        // A rectangular fill would erase the plate's bevel and gradient. A pixel is rebuilt if
        // it deviates from its own row's plate colour (that catches the old star AND its soft
        // shadow), or if it lies inside the new glyph's silhouette (dilated by 2px so the glyph
        // has clean plate to draw on). Everything else, including the bevel and stripe, is
        // untouched.
        double[] cov = Tryzub.Coverage(cw, ch, 0, 0, gcx, gcy, gh, 4, bold);
        bool[] foot = new bool[cw * ch];
        for (int k = 0; k < foot.Length; k++) if (cov[k] > 0.0005) foot[k] = true;
        for (int d = 0; d < 2; d++)
        {
            bool[] nx = (bool[])foot.Clone();
            for (int y = iy0; y <= iy1; y++)
                for (int x = ix0; x <= ix1; x++)
                {
                    int k = y * cw + x;
                    if (foot[k]) continue;
                    if ((x > 0 && foot[k - 1]) || (x < cw - 1 && foot[k + 1]) ||
                        (y > 0 && foot[k - cw]) || (y < ch - 1 && foot[k + cw])) nx[k] = true;
                }
            foot = nx;
        }

        int rebuilt = 0;
        for (int y = iy0; y <= iy1; y++)
        {
            double pl = 0.299 * rowR[y] + 0.587 * rowG[y] + 0.114 * rowB[y];
            for (int x = ix0; x <= ix1; x++)
            {
                int i = (y0 + y) * W + (x0 + x);
                bool deviates = Math.Abs(Lum(i) - pl) > 14;
                if (!deviates && !foot[y * cw + x]) continue;
                P[i * 4] = (byte)rowB[y]; P[i * 4 + 1] = (byte)rowG[y]; P[i * 4 + 2] = (byte)rowR[y];
                rebuilt++;
            }
        }
"@

$c = $c.Substring(0, $i) + $new + $c.Substring($j)

# remove the now-duplicate coverage computation in step 5
$c = $c.Replace("        double[] cov = Tryzub.Coverage(cw, ch, 0, 0, gcx, gcy, gh, 4, bold);`r`n        int solid = 0;", "        int solid = 0;")
$c = $c.Replace("        double[] cov = Tryzub.Coverage(cw, ch, 0, 0, gcx, gcy, gh, 4, bold);`n        int solid = 0;", "        int solid = 0;")

Set-Content $p $c -Encoding ASCII
Write-Output "patched"
