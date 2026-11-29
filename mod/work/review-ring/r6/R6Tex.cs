// R6Tex.cs - subject segmentation by local texture energy, then morphological cleanup.
// Backgrounds in both pipelines are smooth; subjects carry surface detail. This works on
// BOTH the renderer's gradient backdrop and the generator's dark plate.
using System;
using System.Collections.Generic;

namespace R6Tex
{
    public static class T
    {
        // local std-dev of luminance in a (2r+1)^2 window
        public static double[] LocalSd(double[] lum, int W, int H, int r)
        {
            double[] o = new double[W * H];
            for (int y = 0; y < H; y++)
                for (int x = 0; x < W; x++)
                {
                    double s = 0, s2 = 0; int k = 0;
                    for (int dy = -r; dy <= r; dy++)
                    {
                        int yy = y + dy; if (yy < 0 || yy >= H) continue;
                        for (int dx = -r; dx <= r; dx++)
                        {
                            int xx = x + dx; if (xx < 0 || xx >= W) continue;
                            double v = lum[yy * W + xx];
                            s += v; s2 += v * v; k++;
                        }
                    }
                    double m = s / k;
                    double v2 = s2 / k - m * m;
                    o[y * W + x] = v2 > 0 ? Math.Sqrt(v2) : 0;
                }
            return o;
        }

        public static bool[] Close(bool[] m, int W, int H, int n)
        {
            bool[] a = m;
            for (int i = 0; i < n; i++) a = Dilate(a, W, H);
            for (int i = 0; i < n; i++) a = Erode(a, W, H);
            return a;
        }

        public static bool[] Dilate(bool[] m, int W, int H)
        {
            bool[] o = new bool[m.Length];
            for (int y = 0; y < H; y++)
                for (int x = 0; x < W; x++)
                {
                    if (!m[y * W + x]) continue;
                    for (int dy = -1; dy <= 1; dy++)
                    {
                        int yy = y + dy; if (yy < 0 || yy >= H) continue;
                        for (int dx = -1; dx <= 1; dx++)
                        {
                            int xx = x + dx; if (xx < 0 || xx >= W) continue;
                            o[yy * W + xx] = true;
                        }
                    }
                }
            return o;
        }

        public static bool[] Erode(bool[] m, int W, int H)
        {
            bool[] o = new bool[m.Length];
            for (int y = 1; y < H - 1; y++)
                for (int x = 1; x < W - 1; x++)
                    o[y * W + x] = m[y * W + x] && m[y * W + x - 1] && m[y * W + x + 1] && m[(y - 1) * W + x] && m[(y + 1) * W + x];
            return o;
        }

        public static bool[] Largest(bool[] m, int W, int H, out int size)
        {
            int n = W * H;
            int[] label = new int[n];
            int bestLbl = 0, bestSize = 0, cur = 0;
            int[] stack = new int[n];
            for (int i = 0; i < n; i++)
            {
                if (!m[i] || label[i] != 0) continue;
                cur++; int sp = 0; stack[sp++] = i; label[i] = cur; int sz = 0;
                while (sp > 0)
                {
                    int k = stack[--sp]; sz++;
                    int x = k % W, y = k / W;
                    if (x > 0 && m[k - 1] && label[k - 1] == 0) { label[k - 1] = cur; stack[sp++] = k - 1; }
                    if (x < W - 1 && m[k + 1] && label[k + 1] == 0) { label[k + 1] = cur; stack[sp++] = k + 1; }
                    if (y > 0 && m[k - W] && label[k - W] == 0) { label[k - W] = cur; stack[sp++] = k - W; }
                    if (y < H - 1 && m[k + W] && label[k + W] == 0) { label[k + W] = cur; stack[sp++] = k + W; }
                }
                if (sz > bestSize) { bestSize = sz; bestLbl = cur; }
            }
            bool[] o = new bool[n];
            for (int i = 0; i < n; i++) o[i] = label[i] == bestLbl;
            size = bestSize;
            return o;
        }

        // full pipeline: local-sd -> Otsu on the sd field -> close -> largest blob -> fill holes
        public static bool[] Subject(double[] lum, int W, int H, int radius, int closeN, double sdScale)
        {
            double[] sd = LocalSd(lum, W, H, radius);
            double maxSd = 0;
            foreach (double v in sd) if (v > maxSd) maxSd = v;
            // Otsu over the sd histogram scaled to 0..255
            int[] hist = new int[256];
            for (int i = 0; i < sd.Length; i++)
            {
                int v = (int)Math.Round(sd[i] / (maxSd > 0 ? maxSd : 1) * 255);
                if (v < 0) v = 0; if (v > 255) v = 255;
                hist[v]++;
            }
            int total = sd.Length;
            double sum = 0; for (int i = 0; i < 256; i++) sum += i * (double)hist[i];
            double sumB = 0; int wB = 0; double best = -1; int bestT = 128;
            for (int t = 0; t < 256; t++)
            {
                wB += hist[t]; if (wB == 0) continue;
                int wF = total - wB; if (wF == 0) break;
                sumB += t * (double)hist[t];
                double mB = sumB / wB, mF = (sum - sumB) / wF;
                double between = (double)wB * wF * (mB - mF) * (mB - mF);
                if (between > best) { best = between; bestT = t; }
            }
            double thr = bestT * sdScale;
            bool[] m = new bool[W * H];
            for (int i = 0; i < W * H; i++) m[i] = (sd[i] / (maxSd > 0 ? maxSd : 1) * 255) > thr;
            m = Close(m, W, H, closeN);
            int sz;
            m = Largest(m, W, H, out sz);
            return FillHoles(m, W, H);
        }

        public static bool[] FillHoles(bool[] m, int W, int H)
        {
            // flood from border over !m, then invert
            bool[] outb = new bool[m.Length];
            bool[] seen = new bool[m.Length];
            Queue<int> q = new Queue<int>();
            for (int x = 0; x < W; x++) { En(q, seen, m, x); En(q, seen, m, (H - 1) * W + x); }
            for (int y = 0; y < H; y++) { En(q, seen, m, y * W); En(q, seen, m, y * W + W - 1); }
            while (q.Count > 0)
            {
                int i = q.Dequeue(); int x = i % W, y = i / W;
                if (x > 0) En(q, seen, m, i - 1);
                if (x < W - 1) En(q, seen, m, i + 1);
                if (y > 0) En(q, seen, m, i - W);
                if (y < H - 1) En(q, seen, m, i + W);
            }
            for (int i = 0; i < m.Length; i++) outb[i] = m[i] || !seen[i];
            return outb;
        }

        static void En(Queue<int> q, bool[] seen, bool[] m, int i)
        {
            if (!m[i] && !seen[i]) { seen[i] = true; q.Enqueue(i); }
        }
    }
}
