// R6Images.cs - image ops for the renderer-vs-generator comparison.
// Helpers only; no policy.
using System;
using System.Drawing;
using System.Drawing.Imaging;
using System.Drawing.Drawing2D;
using System.IO;
using System.Collections.Generic;

public static class R6Images
{
    // ---------- TGA (Generals convention: 32bpp type 2, bottom-up) ----------
    public static byte[] ReadTgaTopDown(string path, out int w, out int h)
    {
        byte[] b = File.ReadAllBytes(path);
        w = b[12] | (b[13] << 8);
        h = b[14] | (b[15] << 8);
        int bpp = b[16];
        int desc = b[17];
        bool topOrigin = (desc & 0x20) != 0;
        if (bpp != 32 && bpp != 24) throw new Exception("unsupported TGA bpp " + bpp + " in " + path);
        int bpc = bpp / 8;
        int off = 18 + b[0];
        byte[] outpx = new byte[w * h * 4];
        for (int y = 0; y < h; y++)
        {
            int srcRow = topOrigin ? y : (h - 1 - y);   // file is bottom-up -> flip
            for (int x = 0; x < w; x++)
            {
                int so = off + (srcRow * w + x) * bpc;
                int do_ = (y * w + x) * 4;
                outpx[do_] = b[so + 2];       // R (TGA is BGRA)
                outpx[do_ + 1] = b[so + 1];
                outpx[do_ + 2] = b[so];
                outpx[do_ + 3] = (bpc == 4) ? b[so + 3] : (byte)255;
            }
        }
        return outpx;
    }

    // ---------- image IO via GDI+ (JPEG/PNG read is fine; art PNGs go through WIC elsewhere) ----------
    public static Bitmap LoadBitmap(string path)
    {
        using (var fs = new FileStream(path, FileMode.Open, FileAccess.Read))
        using (var tmp = new Bitmap(fs))
            return new Bitmap(tmp);   // detached copy, no file lock
    }

    public static byte[] BitmapToRgba(Bitmap bmp, out int w, out int h)
    {
        w = bmp.Width; h = bmp.Height;
        var rect = new Rectangle(0, 0, w, h);
        var bd = bmp.LockBits(rect, ImageLockMode.ReadOnly, PixelFormat.Format32bppArgb);
        byte[] bgra = new byte[w * h * 4];
        System.Runtime.InteropServices.Marshal.Copy(bd.Scan0, bgra, 0, bgra.Length);
        bmp.UnlockBits(bd);
        byte[] rgba = new byte[w * h * 4];
        for (int i = 0; i < bgra.Length; i += 4)
        {
            rgba[i] = bgra[i + 2]; rgba[i + 1] = bgra[i + 1]; rgba[i + 2] = bgra[i]; rgba[i + 3] = bgra[i + 3];
        }
        return rgba;
    }

    public static Bitmap RgbaToBitmap(byte[] rgba, int w, int h)
    {
        var bmp = new Bitmap(w, h, PixelFormat.Format32bppArgb);
        var rect = new Rectangle(0, 0, w, h);
        var bd = bmp.LockBits(rect, ImageLockMode.WriteOnly, PixelFormat.Format32bppArgb);
        byte[] bgra = new byte[rgba.Length];
        for (int i = 0; i < rgba.Length; i += 4)
        { bgra[i] = rgba[i + 2]; bgra[i + 1] = rgba[i + 1]; bgra[i + 2] = rgba[i]; bgra[i + 3] = rgba[i + 3]; }
        System.Runtime.InteropServices.Marshal.Copy(bgra, 0, bd.Scan0, bgra.Length);
        bmp.UnlockBits(bd);
        return bmp;
    }

    // High-quality downsample to exact size.
    public static Bitmap Resize(Bitmap src, int w, int h)
    {
        var dst = new Bitmap(w, h, PixelFormat.Format32bppArgb);
        using (var g = Graphics.FromImage(dst))
        {
            g.InterpolationMode = InterpolationMode.HighQualityBicubic;
            g.PixelOffsetMode = PixelOffsetMode.HighQuality;
            g.SmoothingMode = SmoothingMode.HighQuality;
            g.DrawImage(src, new Rectangle(0, 0, w, h), new Rectangle(0, 0, src.Width, src.Height), GraphicsUnit.Pixel);
        }
        return dst;
    }

    // ---------- measurements ----------
    public struct Stats
    {
        public double Lum, Sat, EdgeWhole, EdgeSil, SilCov;
        public int Colours;
    }

    // subject mask: pixels that differ from the median corner colour by > tol
    public static byte[] SubjectMask(byte[] px, int w, int h, int tol)
    {
        int[] cr = new int[4], cg = new int[4], cb = new int[4];
        int pad = Math.Max(2, w / 20);
        int[][] cs = new int[][] {
            new int[]{pad,pad}, new int[]{w-1-pad,pad}, new int[]{pad,h-1-pad}, new int[]{w-1-pad,h-1-pad}
        };
        for (int k = 0; k < 4; k++)
        {
            int x = cs[k][0], y = cs[k][1], o = (y * w + x) * 4;
            cr[k] = px[o]; cg[k] = px[o + 1]; cb[k] = px[o + 2];
        }
        Array.Sort(cr); Array.Sort(cg); Array.Sort(cb);
        int br = (cr[1] + cr[2]) / 2, bg = (cg[1] + cg[2]) / 2, bb = (cb[1] + cb[2]) / 2;
        byte[] m = new byte[w * h];
        for (int i = 0; i < w * h; i++)
        {
            int o = i * 4;
            int d = (Math.Abs(px[o] - br) + Math.Abs(px[o + 1] - bg) + Math.Abs(px[o + 2] - bb)) / 3;
            m[i] = (byte)(d > tol ? 255 : 0);
        }
        return m;
    }

    public static Stats Measure(byte[] px, int w, int h, int tol)
    {
        var st = new Stats();
        var lum = new double[w * h];
        double satSum = 0; double lumSum = 0;
        var set = new HashSet<int>();
        for (int i = 0; i < w * h; i++)
        {
            int o = i * 4;
            int r = px[o], g = px[o + 1], b = px[o + 2];
            double l = 0.299 * r + 0.587 * g + 0.114 * b;
            lum[i] = l; lumSum += l;
            int mx = Math.Max(r, Math.Max(g, b)), mn = Math.Min(r, Math.Min(g, b));
            if (mx > 0) satSum += (mx - mn) / (double)mx;
            set.Add((r << 16) | (g << 8) | b);
        }
        st.Lum = lumSum / (w * h);
        st.Sat = satSum / (w * h);
        st.Colours = set.Count;

        // Sobel
        double edgeSum = 0; int edgeN = 0;
        var mag = new double[w * h];
        for (int y = 1; y < h - 1; y++)
            for (int x = 1; x < w - 1; x++)
            {
                double gx = -lum[(y-1)*w+x-1] - 2*lum[y*w+x-1] - lum[(y+1)*w+x-1]
                            + lum[(y-1)*w+x+1] + 2*lum[y*w+x+1] + lum[(y+1)*w+x+1];
                double gy = -lum[(y-1)*w+x-1] - 2*lum[(y-1)*w+x] - lum[(y-1)*w+x+1]
                            + lum[(y+1)*w+x-1] + 2*lum[(y+1)*w+x] + lum[(y+1)*w+x+1];
                double m2 = Math.Sqrt(gx * gx + gy * gy);
                mag[y * w + x] = m2;
                edgeSum += m2; edgeN++;
            }
        st.EdgeWhole = edgeSum / Math.Max(edgeN, 1);

        // silhouette boundary band: strong edges inside the subject mask's dilated boundary
        byte[] mask = SubjectMask(px, w, h, tol);
        int cov = 0;
        for (int i = 0; i < mask.Length; i++) if (mask[i] > 0) cov++;
        st.SilCov = cov / (double)(w * h);

        double sSum = 0; int sN = 0;
        for (int y = 1; y < h - 1; y++)
            for (int x = 1; x < w - 1; x++)
            {
                int i = y * w + x;
                if (mask[i] == 0) continue;
                // boundary = subject pixel with at least one non-subject 4-neighbour
                if (mask[i - 1] == 0 || mask[i + 1] == 0 || mask[i - w] == 0 || mask[i + w] == 0)
                {
                    if (mag[i] > 20) { sSum += mag[i]; sN++; }
                }
            }
        st.EdgeSil = sN > 0 ? sSum / sN : 0;
        return st;
    }

    // ---------- silhouette similarity ----------
    // Fill the mask to bbox, resize both masks to a common box, IoU.
    public static double MaskIoU(byte[] a, int aw, int ah, byte[] b, int bw, int bh, int box)
    {
        double[] na = Normalize(a, aw, ah, box);
        double[] nb = Normalize(b, bw, bh, box);
        double inter = 0, uni = 0;
        for (int i = 0; i < na.Length; i++)
        {
            double x = na[i] > 0.5 ? 1 : 0, y = nb[i] > 0.5 ? 1 : 0;
            if (x > 0 && y > 0) inter++;
            if (x > 0 || y > 0) uni++;
        }
        return uni > 0 ? inter / uni : 0;
    }

    static double[] Normalize(byte[] m, int w, int h, int box)
    {
        int x0 = w, y0 = h, x1 = -1, y1 = -1;
        for (int y = 0; y < h; y++)
            for (int x = 0; x < w; x++)
                if (m[y * w + x] > 0) { if (x < x0) x0 = x; if (x > x1) x1 = x; if (y < y0) y0 = y; if (y > y1) y1 = y; }
        var outp = new double[box * box];
        if (x1 < x0) return outp;
        int cw = x1 - x0 + 1, ch = y1 - y0 + 1;
        // preserve aspect: fit the longer side to the box, letterbox the other
        double s = Math.Min((double)box / cw, (double)box / ch);
        int nw = Math.Max(1, (int)Math.Round(cw * s)), nh = Math.Max(1, (int)Math.Round(ch * s));
        int ox = (box - nw) / 2, oy = (box - nh) / 2;
        for (int y = 0; y < nh; y++)
            for (int x = 0; x < nw; x++)
            {
                int sx = x0 + (int)(x / s), sy = y0 + (int)(y / s);
                if (sx > x1) sx = x1; if (sy > y1) sy = y1;
                outp[(oy + y) * box + (ox + x)] = m[sy * w + sx] > 0 ? 1 : 0;
            }
        return outp;
    }

    // ---------- montage ----------
    public static void DrawLabel(Graphics g, string text, int x, int y, int size, Color col)
    {
        using (var f = new Font("Segoe UI", size, FontStyle.Bold, GraphicsUnit.Pixel))
        using (var br = new SolidBrush(col))
            g.DrawString(text, f, br, x, y);
    }

    public static void SaveJpg(Bitmap b, string path, int q)
    {
        var enc = ImageCodecInfo.GetImageEncoders();
        ImageCodecInfo jpg = null;
        foreach (var e in enc) if (e.FormatID == ImageFormat.Jpeg.Guid) jpg = e;
        var ps = new EncoderParameters(1);
        ps.Param[0] = new EncoderParameter(System.Drawing.Imaging.Encoder.Quality, (long)q);
        b.Save(path, jpg, ps);
    }
    // Aspect-preserving centre crop to the given target aspect (w/h).
    public static Bitmap CentreCrop(Bitmap src, double targetAspect)
    {
        double a = src.Width / (double)src.Height;
        int cw = src.Width, ch = src.Height, ox = 0, oy = 0;
        if (a > targetAspect)
        {
            cw = Math.Max(1, (int)Math.Round(src.Height * targetAspect));
            ox = (src.Width - cw) / 2;
        }
        else
        {
            ch = Math.Max(1, (int)Math.Round(src.Width / targetAspect));
            oy = (src.Height - ch) / 2;
        }
        var dst = new Bitmap(cw, ch, PixelFormat.Format32bppArgb);
        using (var g = Graphics.FromImage(dst))
        {
            g.DrawImage(src, new Rectangle(0, 0, cw, ch), new Rectangle(ox, oy, cw, ch), GraphicsUnit.Pixel);
        }
        return dst;
    }
}
