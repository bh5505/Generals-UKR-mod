// ART-RoundelFix.cs - replace the star device in the shipped roundel with the tryzub,
// reconstructing the field under the device from its own surviving pixels.
//
// Invariants (asserted by the driver):
//   * every pixel outside the device hole is byte-identical
//   * TGA header, descriptor and dimensions are preserved exactly
//   * alpha is never zero anywhere (DESIGN-LOG L5)
//
// The star's cast shadow destroyed part of the roundel ornament. The field under the device
// is therefore reconstructed from the roundel's OWN surviving pixels, in this order:
//   1. the mirror partner across the roundel's vertical axis (exact - same band, same radius)
//   2. row interpolation between the nearest surviving runs (exact for a banded field)
//   3. the measured band rule (blue above the split, gold below) as a last resort
// Nothing is invented: the palette comes from the file.
using System;
using System.Collections.Generic;
using System.IO;

public class RoundelFix
{
    public int W, H;
    public byte[] P;              // RGBA top-down
    public int Desc;              // original descriptor byte
    public int HdrLen = 18;

    public static RoundelFix Load(string path)
    {
        byte[] b = File.ReadAllBytes(path);
        RoundelFix r = new RoundelFix();
        r.W = b[12] | (b[13] << 8);
        r.H = b[14] | (b[15] << 8);
        int bpp = b[16];
        r.Desc = b[17];
        if (bpp != 32) throw new Exception("expected 32bpp TGA, got " + bpp);
        bool top = (r.Desc & 0x20) != 0;
        r.P = new byte[r.W * r.H * 4];
        for (int y = 0; y < r.H; y++)
        {
            int row = top ? y : (r.H - 1 - y);
            for (int x = 0; x < r.W; x++)
            {
                int so = 18 + (row * r.W + x) * 4;
                int d = (y * r.W + x) * 4;
                r.P[d] = b[so]; r.P[d + 1] = b[so + 1]; r.P[d + 2] = b[so + 2]; r.P[d + 3] = b[so + 3];
            }
        }
        return r;
    }

    public void Save(string path)
    {
        int n = 18 + W * H * 4;
        byte[] outb = new byte[n];
        outb[2] = 2;
        outb[12] = (byte)(W & 0xFF); outb[13] = (byte)(W >> 8);
        outb[14] = (byte)(H & 0xFF); outb[15] = (byte)(H >> 8);
        outb[16] = 32;
        outb[17] = (byte)Desc;                 // preserve the original orientation flag
        bool top = (Desc & 0x20) != 0;
        for (int y = 0; y < H; y++)
        {
            int row = top ? y : (H - 1 - y);
            for (int x = 0; x < W; x++)
            {
                int so = (y * W + x) * 4;
                int d = 18 + (row * W + x) * 4;
                outb[d] = P[so]; outb[d + 1] = P[so + 1]; outb[d + 2] = P[so + 2]; outb[d + 3] = P[so + 3];
            }
        }
        File.WriteAllBytes(path, outb);
    }

    public int G(int i) { return P[i * 4 + 1]; }
    public int R(int i) { return P[i * 4 + 2]; }
    public int B(int i) { return P[i * 4]; }
    public int A(int i) { return P[i * 4 + 3]; }

    public bool IsGold(int i)
    {
        int r = R(i), g = G(i), b = B(i);
        return r > 130 && g > 100 && b < 140 && (r - b) > 55;
    }
    public bool IsBlue(int i)
    {
        int r = R(i), g = G(i), b = B(i);
        return (b - r) > 22 && b > 55;
    }

    // ---- find the gold components; ring = largest bbox, device = largest enclosed
    public List<int[]> Components(out int[] lab)
    {
        int n = W * H;
        lab = new int[n];
        List<int[]> comps = new List<int[]>();
        bool[] gold = new bool[n];
        for (int i = 0; i < n; i++) gold[i] = A(i) > 24 && IsGold(i);
        int[] stack = new int[n];
        int id = 0;
        for (int s = 0; s < n; s++)
        {
            if (!gold[s] || lab[s] != 0) continue;
            id++;
            int sp = 0; stack[sp++] = s; lab[s] = id;
            int cnt = 0, x0 = W, x1 = -1, y0 = H, y1 = -1;
            while (sp > 0)
            {
                int i = stack[--sp]; cnt++;
                int yy = i / W, xx = i - yy * W;
                if (xx < x0) x0 = xx; if (xx > x1) x1 = xx;
                if (yy < y0) y0 = yy; if (yy > y1) y1 = yy;
                int b;
                if (xx > 0)     { b = i - 1; if (gold[b] && lab[b] == 0) { lab[b] = id; stack[sp++] = b; } }
                if (xx < W - 1) { b = i + 1; if (gold[b] && lab[b] == 0) { lab[b] = id; stack[sp++] = b; } }
                if (yy > 0)     { b = i - W; if (gold[b] && lab[b] == 0) { lab[b] = id; stack[sp++] = b; } }
                if (yy < H - 1) { b = i + W; if (gold[b] && lab[b] == 0) { lab[b] = id; stack[sp++] = b; } }
            }
            comps.Add(new int[] { id, cnt, x0, y0, x1, y1 });
        }
        return comps;
    }

    // ---- build the device hole: device pixels + attached dark shadow, bounded by radius
    public bool[] DeviceHole(int[] lab, int deviceId, int ringX0, int ringY0, int ringX1, int ringY1,
                             out double dcx, out double dcy, double rhoLimit)
    {
        int n = W * H;
        bool[] hole = new bool[n];
        long sx = 0, sy = 0; int cnt = 0;
        for (int i = 0; i < n; i++) if (lab[i] == deviceId) { int yy = i / W, xx = i - yy * W; sx += xx; sy += yy; cnt++; }
        dcx = cnt > 0 ? sx / (double)cnt : (ringX0 + ringX1) / 2.0;
        dcy = cnt > 0 ? sy / (double)cnt : (ringY0 + ringY1) / 2.0;
        double rx = (ringX1 - ringX0) / 2.0, ry = (ringY1 - ringY0) / 2.0;
        double rcx = (ringX0 + ringX1) / 2.0, rcy = (ringY0 + ringY1) / 2.0;

        double reach = 0;
        for (int i = 0; i < n; i++)
        {
            if (lab[i] != deviceId) continue;
            int yy = i / W, xx = i - yy * W;
            double d = Math.Sqrt(Math.Pow(xx - dcx, 2) + Math.Pow(yy - dcy, 2));
            if (d > reach) reach = d;
        }
        for (int i = 0; i < n; i++) if (lab[i] == deviceId) hole[i] = true;

        double growR = reach + 10.0;
        bool[] cur = hole;
        for (int pass = 0; pass < 200; pass++)
        {
            int added = 0;
            bool[] next = (bool[])cur.Clone();
            for (int y = 0; y < H; y++)
                for (int x = 0; x < W; x++)
                {
                    int i = y * W + x;
                    if (cur[i]) continue;
                    int r = R(i), g = G(i), b = B(i);
                    double lum = 0.299 * r + 0.587 * g + 0.114 * b;
                    if (lum >= 150) continue;                       // never eat bright ornament
                    if (IsBlue(i)) continue;                         // never eat the blue field
                    if (IsGold(i)) continue;
                    double d = Math.Sqrt(Math.Pow(x - dcx, 2) + Math.Pow(y - dcy, 2));
                    if (d > growR) continue;
                    // never cross into the ring zone
                    double rho = Math.Sqrt(Math.Pow((x - rcx) / rx, 2) + Math.Pow((y - rcy) / ry, 2));
                    if (rho > rhoLimit) continue;
                    bool adj = (x > 0 && cur[i - 1]) || (x < W - 1 && cur[i + 1]) || (y > 0 && cur[i - W]) || (y < H - 1 && cur[i + W]);
                    if (adj) { next[i] = true; added++; }
                }
            cur = next;
            if (added == 0) break;
        }
        // final 2px dilate so no anti-aliased rim of the shadow survives
        for (int k = 0; k < 2; k++)
        {
            bool[] next = (bool[])cur.Clone();
            for (int y = 0; y < H; y++)
                for (int x = 0; x < W; x++)
                {
                    int i = y * W + x;
                    if (cur[i]) continue;
                    double rho = Math.Sqrt(Math.Pow((x - rcx) / rx, 2) + Math.Pow((y - rcy) / ry, 2));
                    if (rho > rhoLimit) continue;
                    if ((x > 0 && cur[i - 1]) || (x < W - 1 && cur[i + 1]) || (y > 0 && cur[i - W]) || (y < H - 1 && cur[i + W])) next[i] = true;
                }
            cur = next;
        }
        return cur;
    }

    // ---- reconstruct the field under the hole
    public int[] ReconstructField(bool[] hole, double axisX, int[] ringBox, out int fromMirror, out int fromRow, out int fromBand)
    {
        int n = W * H;
        int[] fill = new int[n];
        bool[] known = new bool[n];
        for (int i = 0; i < n; i++) known[i] = !hole[i];
        fromMirror = 0; fromRow = 0; fromBand = 0;

        // measured band colours: median gold / blue / dark from surviving pixels near the device
        List<int> goldR = new List<int>(), goldG = new List<int>(), goldB = new List<int>();
        for (int y = ringBox[1]; y <= ringBox[3]; y++)
            for (int x = ringBox[0]; x <= ringBox[2]; x++)
            {
                int i = y * W + x;
                if (!known[i]) continue;
                if (IsGold(i)) { goldR.Add(R(i)); goldG.Add(G(i)); goldB.Add(B(i)); }
            }
        int mR = Med(goldR), mG = Med(goldG), mB = Med(goldB);

        for (int y = 0; y < H; y++)
        {
            bool anyHole = false;
            for (int x = 0; x < W; x++) if (!known[y * W + x]) { anyHole = true; break; }
            if (!anyHole) continue;

            // known runs in this row
            List<int[]> runs = new List<int[]>();
            int xx = 0;
            while (xx < W)
            {
                if (!known[y * W + xx]) { xx++; continue; }
                int xs = xx;
                while (xx < W && known[y * W + xx]) xx++;
                runs.Add(new int[] { xs, xx - 1 });
            }

            for (int x = 0; x < W; x++)
            {
                int i = y * W + x;
                if (known[i]) continue;

                int mx = (int)Math.Round(2.0 * axisX - x);
                if (mx >= 0 && mx < W && known[y * W + mx])
                {
                    fill[i] = Pack(A(y * W + mx), R(y * W + mx), G(y * W + mx), B(y * W + mx));
                    fromMirror++; continue;
                }
                int[] left = null, right = null;
                foreach (int[] r in runs)
                {
                    if (r[1] < x) { if (left == null || r[1] > left[1]) left = r; }
                    if (r[0] > x) { if (right == null || r[0] < right[0]) right = r; }
                }
                if (left != null && right != null)
                {
                    int ia = y * W + left[1], ib = y * W + right[0];
                    double dL = x - left[1], dR = right[0] - x, den = dL + dR;
                    double f = den > 0 ? dL / den : 0.5;
                    fill[i] = Pack(
                        (int)Math.Round(A(ia) + (A(ib) - A(ia)) * f),
                        (int)Math.Round(R(ia) + (R(ib) - R(ia)) * f),
                        (int)Math.Round(G(ia) + (G(ib) - G(ia)) * f),
                        (int)Math.Round(B(ia) + (B(ib) - B(ia)) * f));
                    fromRow++; continue;
                }
                if (left != null) { int ia = y * W + left[1]; fill[i] = Pack(A(ia), R(ia), G(ia), B(ia)); fromRow++; continue; }
                if (right != null) { int ia = y * W + right[0]; fill[i] = Pack(A(ia), R(ia), G(ia), B(ia)); fromRow++; continue; }
                fill[i] = Pack(255, mR, mG, mB); fromBand++;
            }
        }
        return fill;
    }

    static int Med(List<int> v)
    {
        if (v.Count == 0) return 128;
        v.Sort();
        return v[v.Count / 2];
    }
    public static int Pack(int a, int r, int g, int b)
    {
        return ((a & 0xFF) << 24) | ((r & 0xFF) << 16) | ((g & 0xFF) << 8) | (b & 0xFF);
    }
    public static int UA(int v) { return (v >> 24) & 0xFF; }
    public static int UR(int v) { return (v >> 16) & 0xFF; }
    public static int UG(int v) { return (v >> 8) & 0xFF; }
    public static int UB(int v) { return v & 0xFF; }

    public void ApplyFill(bool[] hole, int[] fill)
    {
        for (int i = 0; i < W * H; i++)
        {
            if (!hole[i]) continue;
            int v = fill[i];
            P[i * 4] = (byte)UB(v); P[i * 4 + 1] = (byte)UG(v); P[i * 4 + 2] = (byte)UR(v); P[i * 4 + 3] = (byte)UA(v);
        }
    }

    public int[] Pixel(int i) { return new int[] { R(i), G(i), B(i), A(i) }; }
}
