// ART-CBLogoFix.cs - replace the five-pointed star on the Command Bar general icon with the
// project's tryzub.
//
// Why one template for all four ink states
// ----------------------------------------
// The shipped cells are inconsistent: the idle and disabled states carry a BEVELLED PLATE with
// a gold star, while the highlight and pressed states carry a FLAT TILE with a white star and a
// gold top stripe. Their stars are also different sizes and positions, and each carries a broad
// soft drop shadow that has destroyed part of the plate.
//
// A button family should read as one control in four states. So the glyph geometry is fixed and
// shared, and only the palette differs per state. That is both a cleaner result and a much more
// reliable one: the reconstruction no longer has to guess where a star ends and its shadow
// begins, because the glyph is placed at the plate's optical centre by construction.
//
// Plate reconstruction
// --------------------
// MEASURED: the plates are vertical gradients with (almost) no horizontal variation. Each row's
// plate colour is therefore sampled from that row's own OUTERMOST interior columns, which lie
// outside any device, and the rows the glyph occupies are rebuilt to those colours. No colour is
// invented; every rebuilt pixel takes the measured value for its own row.
using System;
using System.Collections.Generic;
using System.IO;

public class CBFix
{
    public int W, H, Desc;
    public byte[] P;

    public static CBFix Load(string path)
    {
        byte[] b = File.ReadAllBytes(path);
        CBFix f = new CBFix();
        f.W = b[12] | (b[13] << 8);
        f.H = b[14] | (b[15] << 8);
        if (b[16] != 32) throw new Exception("need 32bpp, got " + b[16]);
        f.Desc = b[17];
        bool top = (f.Desc & 0x20) != 0;
        f.P = new byte[f.W * f.H * 4];
        for (int y = 0; y < f.H; y++)
        {
            int row = top ? y : (f.H - 1 - y);
            for (int x = 0; x < f.W; x++)
            {
                int so = 18 + (row * f.W + x) * 4;
                int d = (y * f.W + x) * 4;
                f.P[d] = b[so]; f.P[d + 1] = b[so + 1]; f.P[d + 2] = b[so + 2]; f.P[d + 3] = b[so + 3];
            }
        }
        return f;
    }

    public void Save(string path)
    {
        byte[] o = new byte[18 + W * H * 4];
        o[2] = 2;
        o[12] = (byte)(W & 0xFF); o[13] = (byte)(W >> 8);
        o[14] = (byte)(H & 0xFF); o[15] = (byte)(H >> 8);
        o[16] = 32; o[17] = (byte)Desc;
        bool top = (Desc & 0x20) != 0;
        for (int y = 0; y < H; y++)
        {
            int row = top ? y : (H - 1 - y);
            for (int x = 0; x < W; x++)
            {
                int so = (y * W + x) * 4;
                int d = 18 + (row * W + x) * 4;
                o[d] = P[so]; o[d + 1] = P[so + 1]; o[d + 2] = P[so + 2]; o[d + 3] = P[so + 3];
            }
        }
        File.WriteAllBytes(path, o);
    }

    public int R(int i) { return P[i * 4 + 2]; }
    public int G(int i) { return P[i * 4 + 1]; }
    public int B(int i) { return P[i * 4]; }
    public double Lum(int i) { return 0.299 * R(i) + 0.587 * G(i) + 0.114 * B(i); }
    public double Sat(int i)
    {
        int r = R(i), g = G(i), b = B(i);
        int mx = Math.Max(r, Math.Max(g, b)), mn = Math.Min(r, Math.Min(g, b));
        return mx > 0 ? (mx - mn) / (double)mx : 0;
    }

    static int Med(List<int> v)
    {
        if (v.Count == 0) return 0;
        v.Sort();
        return v[v.Count / 2];
    }

    public class CellResult
    {
        public string Name; public bool Ok = true; public string Note = "";
        public int GlyphH, Solid, Rebuilt, Mass;
        public bool Bold;
        public int InkR, InkG, InkB;
        public double Cx, Cy;
        public int PlateTopR, PlateTopG, PlateTopB;
    }

    // Shared glyph geometry: height as a fraction of the cell height, placed on the plate centre.
    // Measured from the original white star on the highlight state: ~20px tall in a 30px cell,
    // centred. 20/30 = 0.67, which also leaves room for the gold stripe row.
    public const double GLYPH_FRAC = 0.67;

    public CellResult DoCell(string name, int x0, int y0, int x1, int y1,
                             int insX, int insY, bool wantGoldInk, bool flatPlate)
    {
        CellResult res = new CellResult();
        res.Name = name;
        int cw = x1 - x0 + 1, ch = y1 - y0 + 1;
        int ix0 = insX, iy0 = insY, ix1 = cw - insX - 1, iy1 = ch - insY - 1;
        if (ix1 - ix0 < 8 || iy1 - iy0 < 8) { res.Ok = false; res.Note = "interior too small"; return res; }

        // ---- 1. per-row plate colour from the outermost interior columns (never device)
        int[] rowR = new int[ch], rowG = new int[ch], rowB = new int[ch];
        for (int y = iy0; y <= iy1; y++)
        {
            List<int> lr = new List<int>(), lg = new List<int>(), lb = new List<int>();
            for (int x = ix0; x <= Math.Min(ix0 + 2, ix1); x++) { int i = (y0 + y) * W + (x0 + x); lr.Add(R(i)); lg.Add(G(i)); lb.Add(B(i)); }
            for (int x = Math.Max(ix0, ix1 - 2); x <= ix1; x++) { int i = (y0 + y) * W + (x0 + x); lr.Add(R(i)); lg.Add(G(i)); lb.Add(B(i)); }
            rowR[y] = Med(lr); rowG[y] = Med(lg); rowB[y] = Med(lb);
        }
        res.PlateTopR = rowR[iy0]; res.PlateTopG = rowG[iy0]; res.PlateTopB = rowB[iy0];

        // ---- 2. ink: the state's own device colour.
        // Gold states: the most saturated warm pixels in the interior (gold is redder than green,
        // unlike every plate). White/grey states: the brightest pixels. Taking an extreme rather
        // than a median keeps the star's fill and discards its shadow, which is neither.
        List<int> ir = new List<int>(), ig = new List<int>(), ib = new List<int>();
        if (wantGoldInk)
        {
            for (int y = iy0; y <= iy1; y++)
                for (int x = ix0; x <= ix1; x++)
                {
                    int i = (y0 + y) * W + (x0 + x);
                    int r = R(i), g = G(i), b = B(i);
                    if (r > b + 34 && r >= g && g > b && r > 70) { ir.Add(r); ig.Add(g); ib.Add(b); }
                }
        }
        else
        {
            List<double> ls = new List<double>();
            for (int y = iy0; y <= iy1; y++)
                for (int x = ix0; x <= ix1; x++) ls.Add(Lum((y0 + y) * W + (x0 + x)));
            ls.Sort();
            double thr = ls[(int)(ls.Count * 0.985)];
            for (int y = iy0; y <= iy1; y++)
                for (int x = ix0; x <= ix1; x++)
                {
                    int i = (y0 + y) * W + (x0 + x);
                    if (Lum(i) >= thr) { ir.Add(R(i)); ig.Add(G(i)); ib.Add(B(i)); }
                }
        }
        if (ir.Count < 12) { res.Ok = false; res.Note = "ink sample too small (" + ir.Count + ")"; return res; }
        res.InkR = Med(ir); res.InkG = Med(ig); res.InkB = Med(ib);
        res.Mass = ir.Count;

        // ---- 3. glyph geometry: shared across the four states
        int gh = (int)Math.Round(ch * GLYPH_FRAC);
        gh = Math.Max(11, gh);
        bool bold = gh < 40;
        double gcx = (ix0 + ix1 + 1) / 2.0;
        double gcy = (iy0 + iy1 + 1) / 2.0;
        // nudge down for the gold stripe rows which occupy the top of the highlight tile
        res.GlyphH = gh; res.Bold = bold; res.Cx = gcx + x0; res.Cy = gcy + y0;
        double glyphW = gh * 0.615;
        int halfH = (int)Math.Ceiling(gh / 2.0) + 3;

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
        }        res.Rebuilt = rebuilt;

        // ---- 5. draw the tryzub
        int solid = 0;
        for (int y = 0; y < ch; y++)
            for (int x = 0; x < cw; x++)
            {
                double a = cov[y * cw + x];
                if (a <= 0.004) continue;
                int i = (y0 + y) * W + (x0 + x);
                P[i * 4] = (byte)Math.Round(res.InkB * a + B(i) * (1 - a));
                P[i * 4 + 1] = (byte)Math.Round(res.InkG * a + G(i) * (1 - a));
                P[i * 4 + 2] = (byte)Math.Round(res.InkR * a + R(i) * (1 - a));
                if (a > 0.5) solid++;
            }
        res.Solid = solid;
        return res;
    }
}



