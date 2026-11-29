// R6Img.cs - comparison helpers for the round-6 renderer review. C# 5 (Add-Type compatible).
// Loads PNG (GDI+, read-only) and TGA (bottom-up aware), produces stats, ASCII maps,
// silhouette masks and aligned IoU. No image is ever printed to an agent's context.
using System;
using System.Collections.Generic;
using System.Drawing;
using System.Drawing.Imaging;
using System.IO;
using System.Text;

namespace R6Img
{
    public class Img
    {
        public int W, H;
        public int[] A;              // 0xAARRGGBB, top-down
        public string Name = "";

        public static Img Load(string path)
        {
            Img im = new Img();
            im.Name = Path.GetFileName(path);
            if (path.ToLowerInvariant().EndsWith(".tga")) return LoadTga(path);
            using (Bitmap bm = new Bitmap(path))
            {
                im.W = bm.Width; im.H = bm.Height;
                im.A = new int[im.W * im.H];
                BitmapData bd = bm.LockBits(new Rectangle(0, 0, im.W, im.H),
                    ImageLockMode.ReadOnly, PixelFormat.Format32bppArgb);
                int n = im.W * im.H * 4;
                byte[] buf = new byte[n];
                System.Runtime.InteropServices.Marshal.Copy(bd.Scan0, buf, 0, n);
                bm.UnlockBits(bd);
                for (int i = 0; i < im.W * im.H; i++)
                {
                    byte b = buf[i * 4], g = buf[i * 4 + 1], r = buf[i * 4 + 2], a = buf[i * 4 + 3];
                    im.A[i] = (a << 24) | (r << 16) | (g << 8) | b;
                }
            }
            return im;
        }

        public static Img LoadTga(string path)
        {
            byte[] b = File.ReadAllBytes(path);
            if (b.Length < 19) throw new Exception("bad tga " + path);
            int w = b[12] | (b[13] << 8);
            int h = b[14] | (b[15] << 8);
            int bpp = b[16];
            int desc = b[17];
            bool topDown = (desc & 0x20) != 0;
            int off = 18;
            if (b[1] != 0) off += 256 * 4;
            int div = bpp / 8;
            Img im = new Img();
            im.W = w; im.H = h; im.Name = Path.GetFileName(path);
            im.A = new int[w * h];
            for (int fy = 0; fy < h; fy++)
            {
                int ty = topDown ? fy : (h - 1 - fy);
                for (int x = 0; x < w; x++)
                {
                    int o = off + (fy * w + x) * div;
                    int bb = b[o], gg = b[o + 1], rr = b[o + 2];
                    int aa = (div == 4) ? b[o + 3] : 255;
                    im.A[ty * w + x] = (aa << 24) | (rr << 16) | (gg << 8) | bb;
                }
            }
            return im;
        }

        public void SaveTga(string path)
        {
            // same convention as DdsOps WriteTga32: 32bpp, bottom-up, descriptor 0x08
            byte[] b = new byte[18 + W * H * 4];
            b[2] = 2;
            b[12] = (byte)(W & 0xFF); b[13] = (byte)((W >> 8) & 0xFF);
            b[14] = (byte)(H & 0xFF); b[15] = (byte)((H >> 8) & 0xFF);
            b[16] = 32; b[17] = 0x08;
            int p = 18;
            for (int fy = 0; fy < H; fy++)
            {
                int ty = H - 1 - fy;
                for (int x = 0; x < W; x++)
                {
                    int c = A[ty * W + x];
                    b[p++] = (byte)(c & 0xFF);
                    b[p++] = (byte)((c >> 8) & 0xFF);
                    b[p++] = (byte)((c >> 16) & 0xFF);
                    b[p++] = (byte)((c >> 24) & 0xFF);
                }
            }
            File.WriteAllBytes(path, b);
        }

        public void SavePng(string path)
        {
            using (Bitmap bm = new Bitmap(W, H, PixelFormat.Format32bppArgb))
            {
                BitmapData bd = bm.LockBits(new Rectangle(0, 0, W, H), ImageLockMode.WriteOnly, PixelFormat.Format32bppArgb);
                byte[] buf = new byte[W * H * 4];
                for (int i = 0; i < W * H; i++)
                {
                    int c = A[i];
                    buf[i * 4] = (byte)(c & 0xFF);
                    buf[i * 4 + 1] = (byte)((c >> 8) & 0xFF);
                    buf[i * 4 + 2] = (byte)((c >> 16) & 0xFF);
                    buf[i * 4 + 3] = (byte)((c >> 24) & 0xFF);
                }
                System.Runtime.InteropServices.Marshal.Copy(buf, 0, bd.Scan0, buf.Length);
                bm.UnlockBits(bd);
                bm.Save(path, ImageFormat.Png);
            }
        }

        public double Lum(int i)
        {
            int c = A[i];
            return 0.299 * ((c >> 16) & 0xFF) + 0.587 * ((c >> 8) & 0xFF) + 0.114 * (c & 0xFF);
        }

        public double[] LumArray()
        {
            double[] l = new double[W * H];
            for (int i = 0; i < l.Length; i++) l[i] = Lum(i);
            return l;
        }

        // ---- ASCII luminance map: R rows x C cols, one char per block. Cheap human read, no image.
        public string AsciiMap(int rows, int cols)
        {
            const string ramp = " .:-=+*#%@";
            StringBuilder sb = new StringBuilder();
            for (int r = 0; r < rows; r++)
            {
                for (int c = 0; c < cols; c++)
                {
                    int x0 = c * W / cols, x1 = (c + 1) * W / cols;
                    int y0 = r * H / rows, y1 = (r + 1) * H / rows;
                    double s = 0; int k = 0;
                    for (int y = y0; y < y1; y++)
                        for (int x = x0; x < x1; x++) { s += Lum(y * W + x); k++; }
                    double v = k > 0 ? s / k : 0;
                    int idx = (int)Math.Round(v / 255.0 * (ramp.Length - 1));
                    if (idx < 0) idx = 0; if (idx > ramp.Length - 1) idx = ramp.Length - 1;
                    sb.Append(ramp[idx]);
                }
                sb.Append('\n');
            }
            return sb.ToString();
        }

        public string Stats(string tag)
        {
            int n = W * H;
            double sum = 0, sat = 0;
            HashSet<int> cols = new HashSet<int>();
            int[] hist = new int[256];
            for (int i = 0; i < n; i++)
            {
                int c = A[i];
                int r = (c >> 16) & 0xFF, g = (c >> 8) & 0xFF, b = c & 0xFF;
                double l = 0.299 * r + 0.587 * g + 0.114 * b;
                sum += l; hist[(int)Math.Round(l)]++;
                int mx = Math.Max(r, Math.Max(g, b)), mn = Math.Min(r, Math.Min(g, b));
                if (mx > 0) sat += (double)(mx - mn) / mx;
                cols.Add(c & 0xFFFFFF);
            }
            double mean = sum / n;
            int cum = 0, p1 = 0, p99 = 255;
            for (int v = 0; v < 256; v++)
            {
                cum += hist[v];
                if (p1 == 0 && cum >= n * 0.01) p1 = v;
                if (cum >= n * 0.99) { p99 = v; break; }
            }
            double[] lum = LumArray();
            double es = 0; int en = 0;
            for (int y = 1; y < H - 1; y++)
                for (int x = 1; x < W - 1; x++)
                {
                    double gx = -lum[(y - 1) * W + x - 1] - 2 * lum[y * W + x - 1] - lum[(y + 1) * W + x - 1]
                              + lum[(y - 1) * W + x + 1] + 2 * lum[y * W + x + 1] + lum[(y + 1) * W + x + 1];
                    double gy = -lum[(y - 1) * W + x - 1] - 2 * lum[(y - 1) * W + x] - lum[(y - 1) * W + x + 1]
                              + lum[(y + 1) * W + x - 1] + 2 * lum[(y + 1) * W + x] + lum[(y + 1) * W + x + 1];
                    es += Math.Sqrt(gx * gx + gy * gy); en++;
                }
            return string.Format("STAT\t{0}\t{1}\t{2}\t{3:F1}\t{4:F3}\t{5:F1}\t{6}\t{7}\t{8}\t{9:F4}",
                tag, W, H, mean, sat / n, es / en, cols.Count, p1, p99, (p99 - p1) / 255.0);
        }
    }

    public static class Sil
    {
        // Background = flood fill from the border over pixels within tol of the border colour.
        // Returns bool[] where true = subject.
        public static bool[] BackgroundFill(Img im, double tol)
        {
            int W = im.W, H = im.H, n = W * H;
            // border reference = mean of the four corner pixels
            int[] ci = new int[] { 0, W - 1, (H - 1) * W, (H - 1) * W + W - 1 };
            int mr = 0, mg = 0, mb = 0;
            foreach (int k in ci) { mr += (im.A[k] >> 16) & 0xFF; mg += (im.A[k] >> 8) & 0xFF; mb += im.A[k] & 0xFF; }
            mr /= 4; mg /= 4; mb /= 4;
            bool[] seed = new bool[n];
            for (int i = 0; i < n; i++)
            {
                int c = im.A[i];
                int d = Math.Abs(((c >> 16) & 0xFF) - mr) + Math.Abs(((c >> 8) & 0xFF) - mg) + Math.Abs((c & 0xFF) - mb);
                if (d <= tol) seed[i] = true;
            }
            bool[] bg = new bool[n];
            Queue<int> q = new Queue<int>();
            for (int x = 0; x < W; x++) { Push(q, bg, seed, x); Push(q, bg, seed, (H - 1) * W + x); }
            for (int y = 0; y < H; y++) { Push(q, bg, seed, y * W); Push(q, bg, seed, y * W + W - 1); }
            while (q.Count > 0)
            {
                int i = q.Dequeue(); int x = i % W, y = i / W;
                if (x > 0) Push(q, bg, seed, i - 1);
                if (x < W - 1) Push(q, bg, seed, i + 1);
                if (y > 0) Push(q, bg, seed, i - W);
                if (y < H - 1) Push(q, bg, seed, i + W);
            }
            bool[] subj = new bool[n];
            for (int i = 0; i < n; i++) subj[i] = !bg[i];
            return subj;
        }

        static void Push(Queue<int> q, bool[] bg, bool[] seed, int i)
        {
            if (seed[i] && !bg[i]) { bg[i] = true; q.Enqueue(i); }
        }

        // Largest connected component of a bool mask (4-connectivity).
        public static bool[] Largest(Img im, bool[] m)
        {
            int W = im.W, H = im.H, n = W * H;
            int[] label = new int[n];
            int best = 0, bestSize = 0, cur = 0;
            int[] stack = new int[n];
            for (int i = 0; i < n; i++)
            {
                if (!m[i] || label[i] != 0) continue;
                cur++;
                int sp = 0; stack[sp++] = i; label[i] = cur; int size = 0;
                while (sp > 0)
                {
                    int k = stack[--sp]; size++;
                    int x = k % W, y = k / W;
                    if (x > 0 && m[k - 1] && label[k - 1] == 0) { label[k - 1] = cur; stack[sp++] = k - 1; }
                    if (x < W - 1 && m[k + 1] && label[k + 1] == 0) { label[k + 1] = cur; stack[sp++] = k + 1; }
                    if (y > 0 && m[k - W] && label[k - W] == 0) { label[k - W] = cur; stack[sp++] = k - W; }
                    if (y < H - 1 && m[k + W] && label[k + W] == 0) { label[k + W] = cur; stack[sp++] = k + W; }
                }
                if (size > bestSize) { bestSize = size; best = cur; }
            }
            bool[] o = new bool[n];
            for (int i = 0; i < n; i++) o[i] = label[i] == best;
            return o;
        }

        // Binary mask as a 120x96 coverage image (255 covered / 0 not).
        public static Img MaskToImg(bool[] m, int W, int H)
        {
            Img im = new Img(); im.W = W; im.H = H; im.A = new int[W * H];
            for (int i = 0; i < W * H; i++)
            {
                int v = m[i] ? 255 : 0;
                im.A[i] = unchecked((int)0xFF000000) | (v << 16) | (v << 8) | v;
            }
            return im;
        }

        public class IoU { public double Score; public int Dx, Dy; public double A, B, I, U; }

        // Aligned IoU: search small translations so framing differences do not dominate.
        public static IoU Best(bool[] a, bool[] b, int W, int H, int range)
        {
            IoU best = new IoU(); best.Score = -1;
            for (int dy = -range; dy <= range; dy++)
                for (int dx = -range; dx <= range; dx++)
                {
                    int inter = 0, uni = 0;
                    for (int y = 0; y < H; y++)
                    {
                        int sy = y + dy; if (sy < 0 || sy >= H) continue;
                        for (int x = 0; x < W; x++)
                        {
                            int sx = x + dx; if (sx < 0 || sx >= W) continue;
                            int ia = y * W + x, ib = sy * W + sx;
                            if (a[ia] && b[ib]) inter++;
                            if (a[ia] || b[ib]) uni++;
                        }
                    }
                    if (uni == 0) continue;
                    double s = (double)inter / uni;
                    if (s > best.Score) { best.Score = s; best.Dx = dx; best.Dy = dy; best.I = inter; best.U = uni; }
                }
            return best;
        }

        public static int Count(bool[] m) { int c = 0; foreach (bool b in m) if (b) c++; return c; }

        // Area-average a coverage bool mask WxH down by integer factor.
        public static bool[] Down(bool[] m, int W, int H, int f)
        {
            int w = W / f, h = H / f;
            bool[] o = new bool[w * h];
            for (int y = 0; y < h; y++)
                for (int x = 0; x < w; x++)
                {
                    int c = 0;
                    for (int sy = 0; sy < f; sy++)
                        for (int sx = 0; sx < f; sx++)
                            if (m[(y * f + sy) * W + (x * f + sx)]) c++;
                    o[y * w + x] = c * 2 >= f * f;   // majority
                }
            return o;
        }

        // Coverage-mask of an arbitrary image: luminance above a threshold, largest blob.
        public static bool[] LumaSil(Img im, double thresh)
        {
            int n = im.W * im.H;
            bool[] m = new bool[n];
            for (int i = 0; i < n; i++) m[i] = im.Lum(i) >= thresh;
            return Largest(im, m);
        }

        public static string MaskAscii(bool[] m, int W, int H, int rows, int cols)
        {
            StringBuilder sb = new StringBuilder();
            for (int r = 0; r < rows; r++)
            {
                for (int c = 0; c < cols; c++)
                {
                    int x0 = c * W / cols, x1 = (c + 1) * W / cols;
                    int y0 = r * H / rows, y1 = (r + 1) * H / rows;
                    int cov = 0, k = 0;
                    for (int y = y0; y < y1; y++)
                        for (int x = x0; x < x1; x++) { if (m[y * W + x]) cov++; k++; }
                    double f = k > 0 ? (double)cov / k : 0;
                    char ch = f > 0.85 ? '@' : f > 0.6 ? '#' : f > 0.35 ? '+' : f > 0.12 ? '-' : f > 0.02 ? '.' : ' ';
                    sb.Append(ch);
                }
                sb.Append('\n');
            }
            return sb.ToString();
        }
    }
}
