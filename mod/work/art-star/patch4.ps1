$p = "C:\Users\libby\Default Project\tools\ART-CBLogoFix.cs"
$c = Get-Content $p -Raw

# add a Flat option to DoCell signature
$c = $c.Replace(
"    public CellResult DoCell(string name, int x0, int y0, int x1, int y1,
                             int insX, int insY, bool wantGoldInk)",
"    public CellResult DoCell(string name, int x0, int y0, int x1, int y1,
                             int insX, int insY, bool wantGoldInk, bool flatPlate)")

# after row colours are computed, add flat-plate override + larger glyph for flat cells
$anchor = "        res.PlateTopR = rowR[iy0]; res.PlateTopG = rowG[iy0]; res.PlateTopB = rowB[iy0];"
$add = @"
        res.PlateTopR = rowR[iy0]; res.PlateTopG = rowG[iy0]; res.PlateTopB = rowB[iy0];

        // FLAT mode (the two bevelled states). Their interior carries a strong vertical sheen
        // from the bevel, so a per-row fill reproduces a grey gradient the star never sat on.
        // Instead: measure the true plate colour from the darkest quartile of the interior
        // (that excludes the bevel sheen, the gold star and its shadow), fill the interior flat,
        // and draw a larger glyph. The bevel itself is untouched.
        if (flatPlate)
        {
            List<double> lv = new List<double>();
            for (int y = iy0; y <= iy1; y++)
                for (int x = ix0; x <= ix1; x++) lv.Add(Lum((y0 + y) * W + (x0 + x)));
            lv.Sort();
            double darkThr = lv[(int)(lv.Count * 0.30)];
            List<int> pr = new List<int>(), pg = new List<int>(), pb = new List<int>();
            for (int y = iy0; y <= iy1; y++)
                for (int x = ix0; x <= ix1; x++)
                {
                    int i = (y0 + y) * W + (x0 + x);
                    if (Lum(i) > darkThr) continue;
                    pr.Add(R(i)); pg.Add(G(i)); pb.Add(B(i));
                }
            if (pr.Count >= 20)
            {
                int fR = Med(pr), fG = Med(pg), fB = Med(pb);
                for (int y = iy0; y <= iy1; y++)
                    for (int x = ix0; x <= ix1; x++)
                    {
                        int i = (y0 + y) * W + (x0 + x);
                        P[i * 4] = (byte)fB; P[i * 4 + 1] = (byte)fG; P[i * 4 + 2] = (byte)fR;
                    }
                res.PlateTopR = fR; res.PlateTopG = fG; res.PlateTopB = fB;
                for (int y = iy0; y <= iy1; y++) { rowR[y] = fR; rowG[y] = fG; rowB[y] = fB; }
            }
        }
"@
$c = $c.Replace($anchor, $add)

# larger glyph for flat cells
$c = $c.Replace(
"        int gh = (int)Math.Round(ch * GLYPH_FRAC);
        gh = Math.Max(11, gh);",
"        int gh = (int)Math.Round((iy1 - iy0 + 1) * (flatPlate ? 0.92 : 1.0) * GLYPH_FRAC);
        gh = Math.Max(11, gh);")

Set-Content $p $c -Encoding ASCII
Write-Output "patched: flat-plate mode added"
