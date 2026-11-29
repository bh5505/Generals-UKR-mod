// R6Masks.cs - robust subject masking.
// Border flood-fill instead of corner sampling: background is whatever is connected to the
// image border within a colour tolerance. Works on uniform plates and tolerates gradients.
// Helpers only.

using System;
using System.Collections.Generic;

public static class R6Masks
{
    // mask: 1 = subject, 0 = background
    public static byte[] BorderFloodMask(byte[] px, int w, int h, int tol)
    {
        var bg = new bool[w * h];
        var q = new Queue<int>();
        // seed every border pixel
        for (int x = 0; x < w; x++) { q.Enqueue(x); q.Enqueue((h - 1) * w + x); }
        for (int y = 0; y < h; y++) { q.Enqueue(y * w); q.Enqueue(y * w + w - 1); }

        // reference = median-ish of border pixels
        var cr = new List<int>(); var cg = new List<int>(); var cb = new List<int>();
        for (int x = 0; x < w; x++) { int o = x * 4; cr.Add(px[o]); cg.Add(px[o+1]); cb.Add(px[o+2]); }
        cr.Sort(); cg.Sort(); cb.Sort();
        int refR = cr[cr.Count / 2], refG = cg[cg.Count / 2], refB = cb[cb.Count / 2];

        Func<int, bool> isBg = (int i) =>
        {
            int o = i * 4;
            int d = (Math.Abs(px[o] - refR) + Math.Abs(px[o+1] - refG) + Math.Abs(px[o+2] - refB)) / 3;
            return d <= tol;
        };

        while (q.Count > 0)
        {
            int i = q.Dequeue();
            if (bg[i]) continue;
            if (!isBg(i)) continue;
            bg[i] = true;
            int x = i % w, y = i / w;
            if (x > 0) q.Enqueue(i - 1);
            if (x < w - 1) q.Enqueue(i + 1);
            if (y > 0) q.Enqueue(i - w);
            if (y < h - 1) q.Enqueue(i + w);
        }

        var m = new byte[w * h];
        for (int i = 0; i < w * h; i++) m[i] = bg[i] ? (byte)0 : (byte)1;
        return m;
    }

    // IoU after normalising both masks to a common box, preserving aspect and centring.
    public static double IoUNorm(byte[] a, int aw, int ah, byte[] b, int bw, int bh, int box)
    {
        var na = Norm(a, aw, ah, box);
        var nb = Norm(b, bw, bh, box);
        double inter = 0, uni = 0;
        for (int i = 0; i < na.Length; i++)
        {
            bool x = na[i], y = nb[i];
            if (x && y) inter++;
            if (x || y) uni++;
        }
        return uni > 0 ? inter / uni : 0;
    }

    static bool[] Norm(byte[] m, int w, int h, int box)
    {
        int x0 = w, y0 = h, x1 = -1, y1 = -1;
        for (int y = 0; y < h; y++)
            for (int x = 0; x < w; x++)
                if (m[y * w + x] != 0)
                { if (x < x0) x0 = x; if (x > x1) x1 = x; if (y < y0) y0 = y; if (y > y1) y1 = y; }
        var o = new bool[box * box];
        if (x1 < x0) return o;
        int cw = x1 - x0 + 1, ch = y1 - y0 + 1;
        double s = Math.Min((double)box / cw, (double)box / ch);
        int nw = Math.Max(1, (int)Math.Round(cw * s)), nh = Math.Max(1, (int)Math.Round(ch * s));
        int ox = (box - nw) / 2, oy = (box - nh) / 2;
        for (int y = 0; y < nh; y++)
            for (int x = 0; x < nw; x++)
            {
                int sx = x0 + (int)(x / s), sy = y0 + (int)(y / s);
                if (sx > x1) sx = x1;
                if (sy > y1) sy = y1;
                o[(oy + y) * box + (ox + x)] = m[sy * w + sx] != 0;
            }
        return o;
    }

    public static int Coverage(byte[] m) { int c = 0; foreach (var v in m) if (v != 0) c++; return c; }

    public static double AspectOf(byte[] m, int w, int h)
    {
        int x0 = w, y0 = h, x1 = -1, y1 = -1;
        for (int y = 0; y < h; y++)
            for (int x = 0; x < w; x++)
                if (m[y * w + x] != 0)
                { if (x < x0) x0 = x; if (x > x1) x1 = x; if (y < y0) y0 = y; if (y > y1) y1 = y; }
        if (x1 < x0) return 0;
        return (x1 - x0 + 1) / (double)(y1 - y0 + 1);
    }
}
