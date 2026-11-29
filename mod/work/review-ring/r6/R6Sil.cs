// R6Sil.cs - silhouette extraction + alignment, round 6.
using System;
using System.Collections.Generic;
using System.Text;

namespace R6Sil
{
    public static class S
    {
        public static int Otsu(double[] lum)
        {
            int[] h = new int[256];
            foreach (double d in lum) { int v = (int)Math.Round(d); if (v < 0) v = 0; if (v > 255) v = 255; h[v]++; }
            int total = lum.Length;
            double sum = 0;
            for (int i = 0; i < 256; i++) sum += i * (double)h[i];
            double sumB = 0; int wB = 0; double best = -1; int bestT = 128;
            for (int t = 0; t < 256; t++)
            {
                wB += h[t];
                if (wB == 0) continue;
                int wF = total - wB;
                if (wF == 0) break;
                sumB += t * (double)h[t];
                double mB = sumB / wB;
                double mF = (sum - sumB) / wF;
                double between = (double)wB * wF * (mB - mF) * (mB - mF);
                if (between > best) { best = between; bestT = t; }
            }
            return bestT;
        }
    }
}
