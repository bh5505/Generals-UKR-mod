// R6Shape.cs - silhouette shape comparison for round 6.
// Extracts a subject silhouette, normalises it to a common box (shape-only, framing-free),
// and scores it against a reference silhouette.
using System;
using System.Collections.Generic;

namespace R6Shape
{
    public static class Sh
    {
        // Otsu threshold on luminance, then the largest 4-connected bright blob.
        public static bool[] Front(double[] lum, int W, int H)
        {
            int[] hist = new int[256];
            foreach (double d in lum) hist[Clamp((int)Math.Round(d))]++;
            int total = lum.Length;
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
            bool[] m = new bool[W * H];
            for (int i = 0; i < W * H; i++) m[i] = lum[i] > bestT;
            int sz;
            return Largest(m, W, H, out sz);
        }

        static int Clamp(int v) { return v < 0 ? 0 : (v > 255 ? 255 : v); }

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

        public struct Box { public int X0, Y0, X1, Y1; public int W { get { return X1 - X0 + 1; } } public int H { get { return Y1 - Y0 + 1; } } }

        public static Box Bounds(bool[] m, int W, int H)
        {
            Box b = new Box { X0 = W, Y0 = H, X1 = -1, Y1 = -1 };
            for (int y = 0; y < H; y++)
                for (int x = 0; x < W; x++)
                    if (m[y * W + x])
                    {
                        if (x < b.X0) b.X0 = x; if (x > b.X1) b.X1 = x;
                        if (y < b.Y0) b.Y0 = y; if (y > b.Y1) b.Y1 = y;
                    }
            return b;
        }

        // Resample a mask (cropped to its bbox) into a NxN coverage-probability image.
        // Bilinear on the binary field gives a soft mask, which is less brittle than nearest.
        public static double[] Normalize(bool[] m, int W, int H, int N, out double aspect)
        {
            Box b = Bounds(m, W, H);
            if (b.X1 < 0) { aspect = 0; return new double[N * N]; }
            aspect = (double)b.W / b.H;
            double[] o = new double[N * N];
            for (int oy = 0; oy < N; oy++)
            {
                double sy = b.Y0 + (oy + 0.5) * b.H / N - 0.5;
                for (int ox = 0; ox < N; ox++)
                {
                    double sx = b.X0 + (ox + 0.5) * b.W / N - 0.5;
                    o[oy * N + ox] = SampleBil(m, W, H, sx, sy);
                }
            }
            return o;
        }

        static double SampleBil(bool[] m, int W, int H, double x, double y)
        {
            int x0 = (int)Math.Floor(x), y0 = (int)Math.Floor(y);
            double fx = x - x0, fy = y - y0;
            double a = Get(m, W, H, x0, y0), bb = Get(m, W, H, x0 + 1, y0);
            double c = Get(m, W, H, x0, y0 + 1), d = Get(m, W, H, x0 + 1, y0 + 1);
            return (a * (1 - fx) + bb * fx) * (1 - fy) + (c * (1 - fx) + d * fx) * fy;
        }

        static double Get(bool[] m, int W, int H, int x, int y)
        {
            if (x < 0 || y < 0 || x >= W || y >= H) return 0;
            return m[y * W + x] ? 1 : 0;
        }

        // Soft IoU between two normalised coverage images.
        public static double SoftIoU(double[] a, double[] b)
        {
            double inter = 0, uni = 0;
            for (int i = 0; i < a.Length; i++)
            {
                inter += Math.Min(a[i], b[i]);
                uni += Math.Max(a[i], b[i]);
            }
            return uni <= 0 ? 0 : inter / uni;
        }

        public static string Ascii(double[] n, int N)
        {
            System.Text.StringBuilder sb = new System.Text.StringBuilder();
            for (int y = 0; y < N; y++)
            {
                for (int x = 0; x < N; x++)
                {
                    double v = n[y * N + x];
                    sb.Append(v > 0.8 ? '@' : v > 0.55 ? '#' : v > 0.3 ? '+' : v > 0.1 ? '-' : '.');
                }
                sb.Append('\n');
            }
            return sb.ToString();
        }
    }
}
