// R6SetStats.cs - set-level measurements for a candidate icon pipeline, at native size.
// Answers the user's original complaints: "pale", "samey", "grass-tile backgrounds".
// Helpers only.

using System;
using System.Drawing;
using System.Collections.Generic;

public static class R6SetStats
{
    public struct Cell
    {
        public string Name;
        public byte[] Px;
        public int W, H;
    }

    // background uniformity: std-dev of the four corner patches (lower = cleaner plate)
    public static double BgStdDev(byte[] px, int w, int h)
    {
        int pad = Math.Max(2, Math.Min(w, h) / 12);
        var vals = new List<double>();
        int[][] corners = new int[][] {
            new int[]{0,0}, new int[]{w-pad,0}, new int[]{0,h-pad}, new int[]{w-pad,h-pad}
        };
        foreach (var c in corners)
            for (int y = c[1]; y < c[1] + pad; y++)
                for (int x = c[0]; x < c[0] + pad; x++)
                {
                    int o = (y * w + x) * 4;
                    vals.Add(0.299 * px[o] + 0.587 * px[o+1] + 0.114 * px[o+2]);
                }
        double m = 0; foreach (var v in vals) m += v; m /= vals.Count;
        double s = 0; foreach (var v in vals) s += (v - m) * (v - m);
        return Math.Sqrt(s / vals.Count);
    }

    // mean luminance / saturation / edge for a cell
    public static double[] CellStats(byte[] px, int w, int h)
    {
        double lumSum = 0, satSum = 0;
        var lum = new double[w * h];
        for (int i = 0; i < w * h; i++)
        {
            int o = i * 4;
            int r = px[o], g = px[o+1], b = px[o+2];
            lum[i] = 0.299 * r + 0.587 * g + 0.114 * b;
            lumSum += lum[i];
            int mx = Math.Max(r, Math.Max(g, b)), mn = Math.Min(r, Math.Min(g, b));
            if (mx > 0) satSum += (mx - mn) / (double)mx;
        }
        double eSum = 0; int eN = 0;
        for (int y = 1; y < h - 1; y++)
            for (int x = 1; x < w - 1; x++)
            {
                double gx = -lum[(y-1)*w+x-1] - 2*lum[y*w+x-1] - lum[(y+1)*w+x-1]
                            + lum[(y-1)*w+x+1] + 2*lum[y*w+x+1] + lum[(y+1)*w+x+1];
                double gy = -lum[(y-1)*w+x-1] - 2*lum[(y-1)*w+x] - lum[(y-1)*w+x+1]
                            + lum[(y+1)*w+x-1] + 2*lum[(y+1)*w+x] + lum[(y+1)*w+x+1];
                eSum += Math.Sqrt(gx * gx + gy * gy); eN++;
            }
        return new double[] { lumSum / (w*h), satSum / (w*h), eSum / eN };
    }

    // Pearson correlation of luminance, centre-cropped to the smaller size
    public static double LumCorr(byte[] a, int aw, int ah, byte[] b, int bw, int bh)
    {
        int cw = Math.Min(aw, bw), ch = Math.Min(ah, bh);
        var la = new double[cw * ch]; var lb = new double[cw * ch];
        for (int y = 0; y < ch; y++)
            for (int x = 0; x < cw; x++)
            {
                int oa = (y * aw + x) * 4, ob = (y * bw + x) * 4;
                la[y*cw+x] = 0.299*a[oa] + 0.587*a[oa+1] + 0.114*a[oa+2];
                lb[y*cw+x] = 0.299*b[ob] + 0.587*b[ob+1] + 0.114*b[ob+2];
            }
        double ma = 0, mb = 0;
        for (int i = 0; i < la.Length; i++) { ma += la[i]; mb += lb[i]; }
        ma /= la.Length; mb /= lb.Length;
        double num = 0, da = 0, db = 0;
        for (int i = 0; i < la.Length; i++)
        {
            num += (la[i]-ma)*(lb[i]-mb); da += (la[i]-ma)*(la[i]-ma); db += (lb[i]-mb)*(lb[i]-mb);
        }
        if (da <= 0 || db <= 0) return 0;
        return num / Math.Sqrt(da * db);
    }
}
