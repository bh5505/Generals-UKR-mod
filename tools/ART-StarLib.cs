// ART-StarLib.cs - compiled star-detector helper (PS 5.1 is far too slow for 1M-px blobs).
// Loaded by ART-StarSweep.ps1 via Add-Type -Path. Keep ASCII-only per project rule.
using System;
using System.Collections.Generic;
using System.IO;

public class StarCand
{
    public string File;
    public int Px, X, Y, W, H, Score, Peaks, BottomRuns;
    public double Fill, RelMaxY, WaistRatio, LegRatio, Symmetry;
    public int LumMin;
    public string Band;
}

public class TgaImg
{
    public int W, H;
    public byte[] P;   // RGBA, top-down

    public static TgaImg Load(string path)
    {
        byte[] b = File.ReadAllBytes(path);
        if (b.Length < 18) return null;
        int idlen = b[0], cmap = b[1], type = b[2];
        if (cmap != 0 || (type != 2 && type != 3)) return null;
        int w = b[12] | (b[13] << 8);
        int h = b[14] | (b[15] << 8);
        int bpp = b[16], desc = b[17];
        if (w <= 0 || h <= 0) return null;
        if (bpp != 32 && bpp != 24 && bpp != 8) return null;
        int st = bpp / 8;
        int off = 18 + idlen;
        bool top = (desc & 0x20) != 0;
        if ((long)off + (long)w * h * st > b.Length) return null;
        TgaImg t = new TgaImg();
        t.W = w; t.H = h; t.P = new byte[w * h * 4];
        for (int y = 0; y < h; y++)
        {
            int row = top ? y : (h - 1 - y);
            int rowBase = off + row * w * st;
            int dstBase = y * w * 4;
            for (int x = 0; x < w; x++)
            {
                int so = rowBase + x * st;
                int d = dstBase + x * 4;
                if (bpp == 8)
                {
                    byte v = b[so];
                    t.P[d] = v; t.P[d + 1] = v; t.P[d + 2] = v; t.P[d + 3] = 255;
                }
                else
                {
                    t.P[d] = b[so + 2];
                    t.P[d + 1] = b[so + 1];
                    t.P[d + 2] = b[so];
                    t.P[d + 3] = (bpp == 32) ? b[so + 3] : (byte)255;
                }
            }
        }
        return t;
    }
}

public class StarScan
{
    // Run-length helper: number of on-runs in a row, plus total width and the widest run.
    static void RowRuns(bool[] m, int w, int h, int y, out int runs, out int total, out int widest, out int widestStart)
    {
        runs = 0; total = 0; widest = 0; widestStart = -1;
        int baseI = y * w;
        bool inRun = false; int cs = 0;
        for (int x = 0; x < w; x++)
        {
            bool v = m[baseI + x];
            if (v && !inRun) { inRun = true; cs = x; runs++; }
            else if (!v && inRun)
            {
                inRun = false; int len = x - cs; total += len;
                if (len > widest) { widest = len; widestStart = cs; }
            }
        }
        if (inRun) { int len = w - cs; total += len; if (len > widest) { widest = len; widestStart = cs; } }
    }

    // Score one connected blob. Returns score 0..8, or null-like score<0 if unusable.
    public static StarCand ScoreBlob(bool[] m, int bw, int bh)
    {
        int area = 0;
        for (int i = 0; i < m.Length; i++) if (m[i]) area++;
        if (area < 24) return null;
        double fill = area / (double)(bw * bh);

        int[] wid = new int[bh];
        int[] runs = new int[bh];
        int[] widestRun = new int[bh];
        for (int y = 0; y < bh; y++)
        {
            int r, tot, wr, ws;
            RowRuns(m, bw, bh, y, out r, out tot, out wr, out ws);
            wid[y] = tot; runs[y] = r; widestRun[y] = wr;
        }
        int maxW = 0, maxY = 0;
        for (int y = 0; y < bh; y++) if (wid[y] > maxW) { maxW = wid[y]; maxY = y; }
        if (maxW < 4) return null;
        double relMaxY = maxY / (double)Math.Max(1, bh - 1);

        // ---- the decisive 5-point test: in the lower half there is a row that is split into
        //      EXACTLY TWO runs (the notch between the two legs), narrower than the shoulders.
        int notchY = -1, notchW = 0;
        int yStart = Math.Max(maxY + 1, (int)(bh * 0.30));
        for (int y = yStart; y < bh - 1; y++)
        {
            if (runs[y] != 2) continue;
            if (wid[y] >= maxW * 0.90) continue;
            notchY = y; notchW = wid[y];
            break;
        }
        // ---- legs flare: below the notch, total width rises again
        double legRatio = 0;
        if (notchY >= 0)
        {
            int after = 0;
            for (int y = notchY + 1; y < bh; y++) if (wid[y] > after) after = wid[y];
            legRatio = after / (double)Math.Max(1, notchW);
        }
        // ---- bottom band must end in two separate tips
        int bottomRuns = 0;
        for (int y = Math.Max(0, (int)(bh * 0.85)); y < bh; y++) if (runs[y] > bottomRuns) bottomRuns = runs[y];

        // ---- bilateral symmetry of the mask
        long symTot = 0, symOk = 0;
        for (int y = 0; y < bh; y++)
            for (int x = 0; x < bw; x++)
            {
                int mx = bw - 1 - x;
                if (mx <= x) continue;
                symTot++;
                if (m[y * bw + x] == m[y * bw + mx]) symOk++;
            }
        double sym = symTot > 0 ? symOk / (double)symTot : 0;

        int score = 0;
        if (relMaxY >= 0.10 && relMaxY <= 0.55) score += 1;          // shoulders high
        if (fill >= 0.18 && fill <= 0.78) score += 1;                // airy, not a block
        if (notchY >= 0) score += 3;                                 // TWO runs = leg notch
        if (notchY >= 0 && legRatio >= 1.15) score += 2;             // legs flare below notch
        if (bottomRuns == 2) score += 1;                             // ends in two tips
        if (sym >= 0.90) score += 1;                                 // symmetric

        StarCand c = new StarCand();
        c.Score = score; c.Px = area; c.W = bw; c.H = bh;
        c.Fill = fill; c.RelMaxY = relMaxY;
        c.WaistRatio = notchY >= 0 ? notchW / (double)maxW : -1;
        c.LegRatio = legRatio; c.Symmetry = sym; c.BottomRuns = bottomRuns;
        return c;
    }

    // Scan a whole image for bright blobs and score them.
    public static List<StarCand> Scan(TgaImg t, string label, int lumMin, int minBlob, int maxBlob)
    {
        int W = t.W, H = t.H;
        int n = W * H;
        bool[] hit = new bool[n];
        if (lumMin < 0)
        {
            // "device" mode: any saturated bright OR near-white pixel, ignoring the dark plate
            for (int i = 0; i < n; i++)
            {
                int o = i * 4;
                if (t.P[o + 3] < 128) continue;
                int r = t.P[o], g = t.P[o + 1], b = t.P[o + 2];
                int mx = Math.Max(r, Math.Max(g, b));
                int mn = Math.Min(r, Math.Min(g, b));
                double sat = mx > 0 ? (mx - mn) / (double)mx : 0;
                double lum = 0.299 * r + 0.587 * g + 0.114 * b;
                if (lum >= 150 && sat >= 0.25 && b < mx) hit[i] = true;   // warm bright device (gold)
                else if (lum >= 205) hit[i] = true;                        // white device
            }
        }
        else
        {
            for (int i = 0; i < n; i++)
            {
                int o = i * 4;
                if (t.P[o + 3] < 128) continue;
                double lum = 0.299 * t.P[o] + 0.587 * t.P[o + 1] + 0.114 * t.P[o + 2];
                if (lum >= lumMin) hit[i] = true;
            }
        }

        List<StarCand> outl = new List<StarCand>();
        int[] lab = new int[n];
        int[] stack = new int[n];
        for (int s = 0; s < n; s++)
        {
            if (!hit[s] || lab[s] != 0) continue;
            int sp = 0; stack[sp++] = s; lab[s] = 1;
            List<int> px = new List<int>(256);
            int x0 = W, x1 = -1, y0 = H, y1 = -1;
            while (sp > 0)
            {
                int i = stack[--sp];
                px.Add(i);
                int yy = i / W, xx = i - yy * W;
                if (xx < x0) x0 = xx; if (xx > x1) x1 = xx;
                if (yy < y0) y0 = yy; if (yy > y1) y1 = yy;
                int b;
                if (xx > 0)    { b = i - 1; if (hit[b] && lab[b] == 0) { lab[b] = 1; stack[sp++] = b; } }
                if (xx < W - 1){ b = i + 1; if (hit[b] && lab[b] == 0) { lab[b] = 1; stack[sp++] = b; } }
                if (yy > 0)    { b = i - W; if (hit[b] && lab[b] == 0) { lab[b] = 1; stack[sp++] = b; } }
                if (yy < H - 1){ b = i + W; if (hit[b] && lab[b] == 0) { lab[b] = 1; stack[sp++] = b; } }
            }
            int c = px.Count;
            if (c < minBlob || c > maxBlob) continue;
            int bw = x1 - x0 + 1, bh = y1 - y0 + 1;
            if (bw < 9 || bh < 9) continue;
            if (bw > bh * 2.4 || bh > bw * 2.4) continue;
            bool[] m = new bool[bw * bh];
            foreach (int i in px)
            {
                int yy = i / W, xx = i - yy * W;
                m[(yy - y0) * bw + (xx - x0)] = true;
            }
            StarCand sc = ScoreBlob(m, bw, bh);
            if (sc == null) continue;
            sc.File = label; sc.X = x0; sc.Y = y0; sc.LumMin = lumMin;
            outl.Add(sc);
        }
        return outl;
    }
}

// ---------------------------------------------------------------------------
// Tryzub: anti-aliased rendering of the project's stylised trident.
// Geometry follows UiArt.ps1's MEASURED reduction (aspect 0.609, three teeth,
// centre lowest-index tallest, crossbar, tapered drop), re-expressed as
// polygons so it can be rasterised at any size with exact coverage.
// ---------------------------------------------------------------------------
public class TryzubPoly
{
    public double[] X;
    public double[] Y;
    public TryzubPoly(double[] x, double[] y) { X = x; Y = y; }
}

public class Tryzub
{
    // Build the polygon set for a glyph of given height, centred at (cx, cy).
    // Proportions MEASURED from the shipped artist glyph in ukr_faction_emblem.tga
    // (glyph bbox 16x26, aspect 0.615): three parallel teeth occupying rel y 0.07..0.78,
    // crossbar at rel y 0.78..0.86 (the widest element, full glyph width), then a short
    // neck and a tapered drop to a point at rel y 1.0. Stroke 12-13% of glyph width.
    public static System.Collections.Generic.List<TryzubPoly> Build(double cx, double cy, double height)
    { return BuildEx(cx, cy, height, false); }

    // Bold reduction for small sizes. The project's own measurement (UiArt.ps1) is that the
    // literal glyph loses its lateral prongs below ~40px of height and reads as "a crown on a
    // plinth". So this variant widens the prongs and opens the gaps between them: same object,
    // same aspect, same three-tooth silhouette, but it survives 13-24px.
    public static System.Collections.Generic.List<TryzubPoly> BuildEx(double cx, double cy, double height, bool bold)
    {
        double xs = 0.615;           // horizontal scale relative to height
        double y0 = cy - height / 2.0;
        System.Collections.Generic.List<TryzubPoly> L = new System.Collections.Generic.List<TryzubPoly>();

        // helper: polygon from (u,v) unit coords -> absolute
        System.Func<double[], double[], TryzubPoly> P = (ux, uy) =>
        {
            int n = ux.Length;
            double[] ax = new double[n]; double[] ay = new double[n];
            for (int i = 0; i < n; i++) { ax[i] = cx + ux[i] * xs * height; ay[i] = y0 + uy[i] * height; }
            return new TryzubPoly(ax, ay);
        };

        double cw   = bold ? 0.100 : 0.075;   // centre tooth half-width
        double pw   = bold ? 0.200 : 0.130;   // side prong width
        double pout = 0.500;                  // side prong outer edge
        double vtop = 0.070;

        const double V_BAR     = 0.775;
        const double V_BAR_BOT = 0.858;
        const double V_NECK_BOT = 0.930;

        // centre tooth: pointed tip at the very top
        L.Add(P(new double[] { -cw, 0.0, cw, cw, -cw },
                new double[] { 0.105, 0.0, 0.105, V_BAR, V_BAR }));
        // left tooth
        L.Add(P(new double[] { -pout, -(pout - 0.070), -(pout - pw), -(pout - pw), -pout },
                new double[] { vtop + 0.020, vtop, 0.150, V_BAR, V_BAR }));
        // right tooth
        L.Add(P(new double[] {  pout,  (pout - 0.070),  (pout - pw),  (pout - pw),  pout },
                new double[] { vtop + 0.020, vtop, 0.150, V_BAR, V_BAR }));
        // crossbar: full glyph width, the widest element
        L.Add(P(new double[] { -0.500, 0.500, 0.500, -0.500 },
                new double[] {  V_BAR,  V_BAR, V_BAR_BOT, V_BAR_BOT }));
        // neck
        L.Add(P(new double[] { -cw, cw, cw, -cw },
                new double[] { V_BAR_BOT, V_BAR_BOT, V_NECK_BOT, V_NECK_BOT }));
        // tapered drop to a point
        double dw = bold ? 0.165 : 0.135;
        L.Add(P(new double[] { -dw, dw, dw * 0.63, 0.0, -dw * 0.63 },
                new double[] { V_NECK_BOT, V_NECK_BOT, 0.972, 1.0, 0.972 }));
        return L;
    }

    static bool InPoly(TryzubPoly p, double x, double y)
    {
        bool inside = false;
        int n = p.X.Length;
        int j = n - 1;
        for (int i = 0; i < n; i++)
        {
            if (((p.Y[i] > y) != (p.Y[j] > y)) &&
                (x < (p.X[j] - p.X[i]) * (y - p.Y[i]) / (p.Y[j] - p.Y[i]) + p.X[i]))
                inside = !inside;
            j = i;
        }
        return inside;
    }

    public static bool Inside(System.Collections.Generic.List<TryzubPoly> L, double x, double y)
    {
        for (int k = 0; k < L.Count; k++) if (InPoly(L[k], x, y)) return true;
        return false;
    }

    // Coverage over a w*h box (absolute device coords via ox,oy).
    public static double[] Coverage(int w, int h, int ox, int oy, double cx, double cy, double height, int ss)
    {
        return Coverage(w, h, ox, oy, cx, cy, height, ss, false);
    }

    public static double[] Coverage(int w, int h, int ox, int oy, double cx, double cy, double height, int ss, bool bold)
    {
        var L = BuildEx(cx, cy, height, bold);
        double[] cov = new double[w * h];
        double inv = 1.0 / (ss * ss);
        for (int y = 0; y < h; y++)
        {
            for (int x = 0; x < w; x++)
            {
                int hit = 0;
                for (int sy = 0; sy < ss; sy++)
                {
                    double py = oy + y + (sy + 0.5) / ss;
                    for (int sx = 0; sx < ss; sx++)
                    {
                        double px = ox + x + (sx + 0.5) / ss;
                        if (Inside(L, px, py)) hit++;
                    }
                }
                cov[y * w + x] = hit * inv;
            }
        }
        return cov;
    }
}
