# gen-ukr-music.ps1 -- synthesise the Ukraine faction music.
# Pure ASCII. No external dependencies: rendering, EQ and analysis are C#
# compiled in-process with Add-Type (PS 5.1 => C# 5 syntax only).
#
# WHY THIS EXISTS
#   The mod ships zero music, so a Ukraine match plays retail End_Credits.mp3 on
#   the load screen and nothing in match. There is no ffmpeg / sox / lame / python
#   on this box, so the track is rendered from scratch here: additive/plucked
#   bandura, sopilka, frame drum, drone, brass, shaker, Schroeder reverb.
#   Nothing is sampled, borrowed or cloned.
#
# OUTPUT
#   out\UKR_Theme.wav    main theme, ~125 s, 44100 stereo 16-bit PCM
#   out\UKR_Score.wav    score-screen sting, ~20 s
#
# HARMONY: D harmonic minor (D E F G A Bb C#). The C# leading tone resolving to D
# is the folk-idiomatic colour; the Bb/A alternation is the modal signature.
#
# The render is deterministic (fixed RNG seed) so re-running gives identical
# bytes; -SelfTest asserts determinism, that silence is rejected, that a DC
# file is rejected, and that the mix is not bass-only (the "mud" regression).

param(
  [string]$OutDir = "mod\work\audio\out",
  [switch]$SelfTest
)

$ErrorActionPreference = 'Stop'

$cs = @'
using System;
using System.IO;
using System.Text;

public static class UkrMusic
{
    public const int SR = 44100;
    static double[] mix;
    static int frames;
    static uint rs;

    // ---------- primitives ----------

    static void Seed(uint s) { rs = s; }

    static double Rnd()
    {
        rs = rs * 1664525u + 1013904223u;
        return (double)(rs >> 8) / 16777216.0;
    }

    static double Noise() { return Rnd() * 2.0 - 1.0; }

    // MIDI note number to Hz.
    static double N(double midi) { return 440.0 * Math.Pow(2.0, (midi - 69.0) / 12.0); }

    static void Alloc(double seconds)
    {
        frames = (int)(seconds * SR) + 1;
        mix = new double[frames * 2];
    }

    static void Pan(double pan, out double gl, out double gr)
    {
        double a = (pan + 1.0) * 0.7853981633974483;
        gl = Math.Cos(a);
        gr = Math.Sin(a);
    }

    static void Add(int i, double v, double gl, double gr)
    {
        int k = i * 2;
        if (k >= 0 && k + 1 < mix.Length)
        {
            mix[k] += v * gl;
            mix[k + 1] += v * gr;
        }
    }

    // Plucked string: bandura / kobza. Additive with per-partial decay,
    // slight inharmonicity, and two detuned courses for the doubled-string
    // shimmer. Bright by design (partial rolloff 1.05, not 1.35) because the
    // low-partial-heavy version measured 0.3 percent energy above 6 kHz.
    static void Pluck(double t0, double dur, double f, double amp, double pan, double tau0, int nh)
    {
        double gl, gr;
        Pan(pan, out gl, out gr);
        int i0 = (int)(t0 * SR);
        int n = (int)(dur * SR);
        if (n < 16 || i0 >= frames) return;
        if (i0 + n > frames) n = frames - i0;
        int atk = (int)(0.0018 * SR);
        if (atk < 2) atk = 2;

        for (int d = 0; d < 2; d++)
        {
            double fd = f * (d == 0 ? 0.9965 : 1.0035);
            double a = amp * (d == 0 ? 1.0 : 0.60);
            for (int h = 1; h <= nh; h++)
            {
                double fh = fd * h * (1.0 + 0.00030 * h * h);
                if (fh > SR * 0.45) break;
                double ah = a * Math.Pow(h, -1.05);
                double th = tau0 / (1.0 + 0.38 * (h - 1));
                double w = 6.283185307179586 * fh / SR;
                double wr = Math.Cos(w), wi = Math.Sin(w);
                double ph = Rnd() * 6.283185307179586;
                double cr = Math.Cos(ph), ci = Math.Sin(ph);
                double dec = Math.Exp(-1.0 / (th * SR));
                double env = 0.0;
                for (int i = 0; i < n; i++)
                {
                    if (i <= atk) env = (double)i / atk;
                    else env *= dec;
                    Add(i0 + i, ci * env * ah, gl, gr);
                    double ncr = cr * wr - ci * wi;
                    ci = cr * wi + ci * wr;
                    cr = ncr;
                }
            }
        }
    }

    // Sopilka (wooden flute): 4 partials, delayed vibrato, band-passed breath
    // noise and a short "chiff" transient.
    static void Flute(double t0, double dur, double f, double amp, double pan, double vib)
    {
        double gl, gr;
        Pan(pan, out gl, out gr);
        int i0 = (int)(t0 * SR);
        int n = (int)(dur * SR);
        if (n < 32 || i0 >= frames) return;
        if (i0 + n > frames) n = frames - i0;
        double atk = 0.026 * SR;
        double rel = 0.042 * SR;
        double phase = 0.0;
        double lp1 = 0.0, lp2 = 0.0;
        for (int i = 0; i < n; i++)
        {
            double t = (double)i / SR;
            double env = 1.0;
            if (i < atk) env = (double)i / atk;
            double rem = n - i;
            if (rem < rel) env *= rem / rel;
            double vd = vib * Math.Min(1.0, t / 0.20) * (1.0 + 0.35 * Math.Sin(6.283185307179586 * 0.7 * t));
            double fv = f * (1.0 + vd * Math.Sin(6.283185307179586 * 5.2 * t));
            phase += 6.283185307179586 * fv / SR;
            if (phase > 6283185.307179586) phase -= 6283185.307179586;
            double v = Math.Sin(phase) + 0.30 * Math.Sin(2.0 * phase)
                     + 0.14 * Math.Sin(3.0 * phase) + 0.06 * Math.Sin(4.0 * phase);
            double nz = Noise();
            lp1 += 0.34 * (nz - lp1);
            lp2 += 0.34 * (lp1 - lp2);
            v += 1.05 * (lp1 - lp2) * (0.55 + 0.45 * env);
            if (i < 700)
            {
                double c = 1.0 - (double)i / 700.0;
                v += 0.60 * Noise() * c * c;
            }
            Add(i0 + i, v * env * amp, gl, gr);
        }
    }

    // Frame drum low stroke ("dum"). Fundamental lifted to ~70 Hz from 46 Hz:
    // a 46 Hz fundamental is inaudible on laptop speakers and measured as mud.
    static void Dum(double t0, double amp)
    {
        int i0 = (int)(t0 * SR);
        int n = (int)(0.50 * SR);
        if (i0 >= frames) return;
        if (i0 + n > frames) n = frames - i0;
        double gl, gr;
        Pan(0.0, out gl, out gr);
        double phase = 0.0, lp = 0.0, lp2 = 0.0;
        for (int i = 0; i < n; i++)
        {
            double t = (double)i / SR;
            double env = Math.Exp(-t / 0.130);
            double f = 70.0 + 120.0 * Math.Exp(-t / 0.050);
            phase += 6.283185307179586 * f / SR;
            double v = Math.Sin(phase) * env;
            // second partial gives the drum "body" that survives small speakers
            v += 0.35 * Math.Sin(2.0 * phase) * Math.Exp(-t / 0.055);
            double nz = Noise();
            lp += 0.09 * (nz - lp);
            lp2 += 0.09 * (lp - lp2);
            v += lp2 * Math.Exp(-t / 0.024) * 2.4;
            Add(i0 + i, v * amp, gl, gr);
        }
    }

    // Frame drum rim stroke ("tek").
    static void Tek(double t0, double amp)
    {
        int i0 = (int)(t0 * SR);
        int n = (int)(0.12 * SR);
        if (i0 >= frames) return;
        if (i0 + n > frames) n = frames - i0;
        double gl, gr;
        Pan(0.06, out gl, out gr);
        double phase = 0.0, prev = 0.0;
        for (int i = 0; i < n; i++)
        {
            double t = (double)i / SR;
            double env = Math.Exp(-t / 0.018);
            double nz = Noise();
            double hp = nz - prev;
            prev = nz;
            phase += 6.283185307179586 * 520.0 / SR;
            double v = (hp * 0.55 + Math.Sin(phase) * 0.34) * env;
            Add(i0 + i, v * amp, gl, gr);
        }
    }

    // Shaker. This is the layer that puts real energy in 4-8 kHz; without it
    // the mix measured 0.3 percent above 6 kHz and sounded dull on any system.
    static void Shk(double t0, double amp)
    {
        int i0 = (int)(t0 * SR);
        int n = (int)(0.095 * SR);
        if (i0 >= frames) return;
        if (i0 + n > frames) n = frames - i0;
        double gl, gr;
        Pan(0.30, out gl, out gr);
        double lp = 0.0, prev = 0.0;
        for (int i = 0; i < n; i++)
        {
            double t = (double)i / SR;
            double env = Math.Exp(-t / 0.015) * (1.0 - Math.Exp(-t / 0.004));
            double nz = Noise();
            lp += 0.42 * (nz - lp);      // keep the top octave, but not the hiss
            double hp = lp - prev;
            prev = lp;
            Add(i0 + i, hp * env * amp, gl, gr);
        }
    }

    // Sustained drone: three detuned saws through a one-pole lowpass with a
    // slow amplitude breath.
    static void Drone(double t0, double t1, double f, double amp, double pan, double cut)
    {
        int i0 = (int)(t0 * SR);
        int n = (int)((t1 - t0) * SR);
        if (i0 >= frames) return;
        if (i0 + n > frames) n = frames - i0;
        double gl, gr;
        Pan(pan, out gl, out gr);
        double[] det = new double[] { 0.9972, 1.0, 1.0031 };
        for (int d = 0; d < 3; d++)
        {
            double phase = 0.0, lp = 0.0;
            double fd = f * det[d];
            double att = 2.5 * SR;
            double rel = 2.5 * SR;
            for (int i = 0; i < n; i++)
            {
                double t = (double)i / SR;
                phase += fd / SR;
                if (phase > 1.0) phase -= 1.0;
                double saw = 2.0 * phase - 1.0;
                lp += cut * (saw - lp);
                double breath = 0.72 + 0.28 * Math.Sin(6.283185307179586 * 0.065 * t + d * 1.7);
                double env = 1.0;
                if (i < att) env = (double)i / att;
                double rem = n - i;
                if (rem < rel) env *= rem / rel;
                Add(i0 + i, lp * amp * breath * env, gl, gr);
            }
        }
    }

    // String-pad swell: quiet sustained chord tone under the loud sections.
    static void Pad(double t0, double t1, double f, double amp, double pan)
    {
        int i0 = (int)(t0 * SR);
        int n = (int)((t1 - t0) * SR);
        if (i0 >= frames) return;
        if (i0 + n > frames) n = frames - i0;
        double gl, gr;
        Pan(pan, out gl, out gr);
        double phase = 0.0, lp = 0.0;
        double att = Math.Min(n * 0.45, 3.0 * SR);
        double rel = Math.Min(n * 0.30, 2.0 * SR);
        for (int i = 0; i < n; i++)
        {
            double t = (double)i / SR;
            phase += f / SR;
            if (phase > 1.0) phase -= 1.0;
            double saw = 2.0 * phase - 1.0;
            lp += 0.075 * (saw - lp);
            double trem = 1.0 + 0.10 * Math.Sin(6.283185307179586 * 4.4 * t);
            double env = 1.0;
            if (i < att) env = (double)i / att;
            double rem = n - i;
            if (rem < rel) env *= rem / rel;
            Add(i0 + i, lp * amp * trem * env, gl, gr);
        }
    }

    // Low brass / horn stab.
    static void Brass(double t0, double midi, double amp, double pan)
    {
        double gl, gr;
        Pan(pan, out gl, out gr);
        int i0 = (int)(t0 * SR);
        int n = (int)(0.70 * SR);
        if (i0 >= frames) return;
        if (i0 + n > frames) n = frames - i0;
        double[] mult = new double[] { 1.0, 1.5, 2.0, 3.0 };
        double[] mamp = new double[] { 1.0, 0.60, 0.45, 0.20 };
        for (int k = 0; k < 4; k++)
        {
            double f = N(midi) * mult[k];
            double phase = 0.0, lp = 0.0;
            for (int i = 0; i < n; i++)
            {
                double t = (double)i / SR;
                phase += f / SR;
                if (phase > 1.0) phase -= 1.0;
                double saw = 2.0 * phase - 1.0;
                double cut = 0.16 + 0.30 * Math.Exp(-t / 0.10);
                lp += cut * (saw - lp);
                double env = Math.Exp(-t / 0.26) * (1.0 - Math.Exp(-t / 0.010));
                Add(i0 + i, lp * env * mamp[k] * amp, gl, gr);
            }
        }
    }

    // ---------- mix stages ----------

    static void Reverb(double wet)
    {
        int[] dl = new int[] { 1687, 1601, 2053, 2251 };
        double[] fb = new double[] { 0.83, 0.82, 0.81, 0.80 };
        double[] damp = new double[] { 0.30, 0.32, 0.28, 0.34 };
        double[] wb = new double[frames * 2];
        for (int ch = 0; ch < 2; ch++)
        {
            double[][] cb = new double[4][];
            int[] ci = new int[4];
            double[] lp = new double[4];
            for (int c = 0; c < 4; c++)
            {
                int L = dl[c] + ch * 23;
                cb[c] = new double[L];
            }
            double[] ap1 = new double[347];
            double[] ap2 = new double[113];
            int a1 = 0, a2 = 0;
            for (int i = 0; i < frames; i++)
            {
                double x = mix[i * 2 + ch] * 0.25;
                double s = 0.0;
                for (int c = 0; c < 4; c++)
                {
                    double[] b = cb[c];
                    int L = b.Length;
                    double y = b[ci[c]];
                    lp[c] = y * (1.0 - damp[c]) + lp[c] * damp[c];
                    b[ci[c]] = x + lp[c] * fb[c];
                    ci[c]++;
                    if (ci[c] >= L) ci[c] = 0;
                    s += y;
                }
                s *= 0.25;
                double t1 = ap1[a1];
                double o1 = -s + t1;
                ap1[a1] = s + o1 * 0.5;
                a1++;
                if (a1 >= ap1.Length) a1 = 0;
                double t2 = ap2[a2];
                double o2 = -o1 + t2;
                ap2[a2] = o1 + o2 * 0.5;
                a2++;
                if (a2 >= ap2.Length) a2 = 0;
                wb[i * 2 + ch] = o2;
            }
        }
        for (int i = 0; i < frames * 2; i++) mix[i] += wb[i] * wet;
    }

    // RBJ biquad, used for the master EQ chain.
    class Bq
    {
        double b0, b1, b2, a1, a2;
        double x1, x2, y1, y2;
        public void Set(double pb0, double pb1, double pb2, double pa0, double pa1, double pa2)
        {
            b0 = pb0 / pa0; b1 = pb1 / pa0; b2 = pb2 / pa0;
            a1 = pa1 / pa0; a2 = pa2 / pa0;
        }
        public double Run(double x)
        {
            double y = b0 * x + b1 * x1 + b2 * x2 - a1 * y1 - a2 * y2;
            x2 = x1; x1 = x;
            y2 = y1; y1 = y;
            if (y > 8.0) y = 8.0;
            if (y < -8.0) y = -8.0;
            return y;
        }
        public void Clear() { x1 = x2 = y1 = y2 = 0.0; }
    }

    static void HighPass(Bq q, double f, double Q)
    {
        double w = 6.283185307179586 * f / SR;
        double cw = Math.Cos(w), sw = Math.Sin(w);
        double al = sw / (2.0 * Q);
        q.Set((1.0 + cw) / 2.0, -(1.0 + cw), (1.0 + cw) / 2.0,
              1.0 + al, -2.0 * cw, 1.0 - al);
    }

    static void Peak(Bq q, double f, double Q, double db)
    {
        double A = Math.Pow(10.0, db / 40.0);
        double w = 6.283185307179586 * f / SR;
        double cw = Math.Cos(w), sw = Math.Sin(w);
        double al = sw / (2.0 * Q);
        q.Set(1.0 + al * A, -2.0 * cw, 1.0 - al * A,
              1.0 + al / A, -2.0 * cw, 1.0 - al / A);
    }

    static void HighShelf(Bq q, double f, double S, double db)
    {
        double A = Math.Pow(10.0, db / 40.0);
        double w = 6.283185307179586 * f / SR;
        double cw = Math.Cos(w), sw = Math.Sin(w);
        double al = sw / 2.0 * Math.Sqrt((A + 1.0 / A) * (1.0 / S - 1.0) + 2.0);
        double sa = 2.0 * Math.Sqrt(A) * al;
        q.Set(A * ((A + 1.0) + (A - 1.0) * cw + sa),
              -2.0 * A * ((A - 1.0) + (A + 1.0) * cw),
              A * ((A + 1.0) + (A - 1.0) * cw - sa),
              (A + 1.0) - (A - 1.0) * cw + sa,
              2.0 * ((A - 1.0) - (A + 1.0) * cw),
              (A + 1.0) - (A - 1.0) * cw - sa);
    }

    static void EqMaster()
    {
        Bq hp = new Bq();
        Bq mud = new Bq();
        Bq shelf = new Bq();
        HighPass(hp, 42.0, 0.707);
        Peak(mud, 165.0, 0.85, -4.5);   // remove the drone/bass pile-up
        HighShelf(shelf, 2600.0, 0.80, 5.5);  // presence
        for (int ch = 0; ch < 2; ch++)
        {
            hp.Clear(); mud.Clear(); shelf.Clear();
            for (int i = 0; i < frames; i++)
            {
                int k = i * 2 + ch;
                double v = mix[k];
                v = hp.Run(v);
                v = mud.Run(v);
                v = shelf.Run(v);
                mix[k] = v;
            }
        }
    }

    static void Master(double peakTarget, double fadeIn, double fadeOut)
    {
        // DC blocker
        for (int ch = 0; ch < 2; ch++)
        {
            double x1 = 0.0, y1 = 0.0;
            for (int i = 0; i < frames; i++)
            {
                int k = i * 2 + ch;
                double x = mix[k];
                double y = x - x1 + 0.995 * y1;
                x1 = x; y1 = y;
                mix[k] = y;
            }
        }
        EqMaster();
        // soft clip: keep the curve gentle. tanh(x*1.15)*0.92 at 0.89 peak
        // measured a crest factor of 5.2, i.e. visibly squashed.
        for (int i = 0; i < frames * 2; i++)
        {
            double v = mix[i];
            mix[i] = Math.Tanh(v * 0.85) * 1.06;
        }
        double pk = 0.0;
        for (int i = 0; i < frames * 2; i++)
        {
            double a = Math.Abs(mix[i]);
            if (a > pk) pk = a;
        }
        if (pk < 1e-9) return;
        double g = peakTarget / pk;
        int fi = (int)(fadeIn * SR);
        int fo = (int)(fadeOut * SR);
        if (fi < 2) fi = 2;
        if (fo < 2) fo = 2;
        for (int f = 0; f < frames; f++)
        {
            double e = 1.0;
            if (f < fi) e *= (double)f / fi;
            int rem = frames - 1 - f;
            if (rem < fo) e *= (double)rem / fo;
            mix[f * 2] *= g * e;
            mix[f * 2 + 1] *= g * e;
        }
    }

    // ---------- the composition ----------

    static double[][] MelA()
    {
        return new double[][]
        {
            new double[]{0.00,74,0.75}, new double[]{0.75,76,0.25}, new double[]{1.00,77,1.00},
            new double[]{2.00,76,0.50}, new double[]{2.50,74,0.50}, new double[]{3.00,73,1.00},
            new double[]{4.00,74,1.50}, new double[]{5.50,69,0.50}, new double[]{6.00,70,1.00},
            new double[]{7.00,69,1.00},
            new double[]{8.00,67,0.50}, new double[]{8.50,69,0.50}, new double[]{9.00,70,1.00},
            new double[]{10.00,69,0.50}, new double[]{10.50,67,0.50}, new double[]{11.00,65,1.00},
            new double[]{12.00,64,1.50}, new double[]{13.50,65,0.50}, new double[]{14.00,64,1.00},
            new double[]{15.00,62,1.00}
        };
    }

    static double[][] MelB()
    {
        return new double[][]
        {
            new double[]{0.00,74,0.75}, new double[]{0.75,76,0.25}, new double[]{1.00,77,1.00},
            new double[]{2.00,79,1.00}, new double[]{3.00,81,1.00},
            new double[]{4.00,79,1.00}, new double[]{5.00,77,0.50}, new double[]{5.50,76,0.50},
            new double[]{6.00,74,1.75},
            new double[]{8.00,76,0.50}, new double[]{8.50,77,0.50}, new double[]{9.00,79,1.00},
            new double[]{10.00,77,0.50}, new double[]{10.50,76,0.50}, new double[]{11.00,74,1.00},
            new double[]{12.00,73,2.00}, new double[]{14.00,74,2.00}
        };
    }

    static void Voice(double tG, double beatSec, double[][] mel, int mode, double gain)
    {
        for (int k = 0; k < mel.Length; k++)
        {
            double off = mel[k][0] * beatSec;
            double f = N(mel[k][1]);
            double d = mel[k][2] * beatSec * 1.05;
            if (mode == 0)
            {
                Flute(tG + off, d, f, 0.30 * gain, 0.08, 0.0045);
            }
            else if (mode == 1)
            {
                Flute(tG + off, d, f, 0.30 * gain, 0.08, 0.0045);
                Flute(tG + off, d, f * 0.6666667, 0.15 * gain, -0.28, 0.0050);
            }
            else if (mode == 2)
            {
                Flute(tG + off, d, f, 0.29 * gain, 0.08, 0.0045);
                Flute(tG + off, d, f * 2.0, 0.11 * gain, -0.22, 0.0040);
            }
            else
            {
                Pluck(tG + off, Math.Max(0.45, d * 1.4), f * 0.5, 0.34 * gain, 0.0, 0.95, 10);
            }
        }
    }

    // Sparse / build / full / peak / break / end
    // NOTE: bars 0-7 are the LOAD SCREEN. The track is first heard for maybe
    // four to fifteen seconds, so it must state the theme immediately - an
    // intro that "builds" from near-silence means the friend hears the quietest
    // part of the piece and nothing else. Level 1 from bar 0.
    static int Level(int barI)
    {
        if (barI < 8) return 1;
        if (barI < 16) return 2;
        if (barI < 24) return 3;
        if (barI < 32) return 4;
        if (barI < 36) return 5;   // break
        if (barI < 44) return 4;
        return 6;                  // outro
    }

    static void Drums(double tBar, double bar, int lv, int ci)
    {
        if (lv == 0 || lv == 5) return;
        double dA = (lv == 1) ? 0.40 : (lv == 2 ? 0.52 : (lv == 3 ? 0.60 : 0.64));
        double tA = (lv == 1) ? 0.16 : (lv == 2 ? 0.21 : (lv == 3 ? 0.24 : 0.25));

        Dum(tBar, dA);
        if (lv >= 2) Dum(tBar + bar * 0.5, dA * 0.80);
        if (lv >= 3) Dum(tBar + bar * 0.625, dA * 0.55);

        Tek(tBar + bar * 0.375, tA);
        if (lv >= 2) Tek(tBar + bar * 0.875, tA);
        if (lv >= 3)
        {
            Tek(tBar + bar * 0.25, tA * 0.90);
            Tek(tBar + bar * 0.75, tA * 0.90);
        }
        if (lv >= 2)
        {
            Shk(tBar + bar * 0.125, 0.16);
            Shk(tBar + bar * 0.375, 0.13);
            Shk(tBar + bar * 0.625, 0.16);
            Shk(tBar + bar * 0.875, 0.13);
        }
        if (lv >= 4)
        {
            Shk(tBar + bar * 0.250, 0.10);
            Shk(tBar + bar * 0.500, 0.10);
            Shk(tBar + bar * 0.750, 0.10);
            Shk(tBar + bar * 0.9375, 0.10);
        }
        if (lv >= 3 && ci == 7)
        {
            for (int s = 0; s < 4; s++) Tek(tBar + bar * 0.75 + s * bar / 16.0, 0.16 + s * 0.025);
        }
    }

    public static void BuildTheme() { BuildThemeCore(true); }
    public static void BuildThemeNoMelody() { BuildThemeCore(false); }

    static void BuildThemeCore(bool withMelody)
    {
        Seed(0x1A2B3C4Du);
        double beat = 60.0 / 92.0;
        double bar = 4.0 * beat;
        int bars = 48;
        Alloc(bars * bar + 3.0);

        int[] bassMidi = new int[] { 38, 46, 41, 36, 38, 46, 43, 45 };
        int[][] tones = new int[][]
        {
            new int[]{50,53,57,62},   // Dm
            new int[]{46,50,53,58},   // Bb
            new int[]{53,57,60,65},   // F
            new int[]{48,52,55,60},   // C
            new int[]{50,53,57,62},   // Dm
            new int[]{46,50,53,58},   // Bb
            new int[]{43,46,50,55},   // Gm
            new int[]{45,49,52,57}    // A  (dominant)
        };
        int[] pat = new int[] { 0, 2, 3, 1, 2, 3, 2, 1 };

        double endT = bars * bar;
        Drone(0.0, endT, N(38), 0.030, -0.12, 0.13);
        Drone(0.0, endT, N(45), 0.016, 0.12, 0.13);

        for (int barI = 0; barI < bars; barI++)
        {
            int ci = barI % 8;
            int lv = Level(barI);
            double tBar = barI * bar;
            int[] tn = tones[ci];

            if (lv == 5)
            {
                // break: tension, no arpeggio, plucked chord tones only
                Pluck(tBar, 2.2, N(tn[0]), 0.20, -0.30, 1.1, 8);
                Pluck(tBar + bar * 0.25, 2.0, N(tn[2]), 0.17, 0.30, 1.1, 8);
                Pluck(tBar + bar * 0.5, 2.2, N(tn[1]), 0.18, -0.15, 1.1, 8);
                Tek(tBar + bar * 0.875, 0.20);
                Pad(tBar, tBar + bar, N(tn[0] + 12), 0.026, -0.25);
                if (ci == 3) Brass(tBar, bassMidi[ci] + 12, 0.34, 0.0);
            }
            else
            {
                double bAmp = (lv == 1) ? 0.15 : (lv == 2 ? 0.17 : (lv == 3 ? 0.18 : 0.19));
                Pluck(tBar, 1.5, N(bassMidi[ci]), bAmp, -0.18, 1.10, 7);
                Pluck(tBar + bar * 0.5, 0.9, N(bassMidi[ci]), bAmp * 0.60, -0.18, 0.70, 6);

                double aAmp = (lv == 1) ? 0.125 : (lv == 2 ? 0.140 : (lv == 3 ? 0.150 : 0.165));
                for (int e = 0; e < 8; e++)
                {
                    double f = N(tn[pat[e]]);
                    double pan = (e % 2 == 0) ? -0.42 : 0.42;
                    Pluck(tBar + e * bar / 8.0, 1.05, f, aAmp, pan, 0.58, 9);
                }

                Drums(tBar, bar, lv, ci);

                if (lv >= 3)
                {
                    Brass(tBar, bassMidi[ci] + 12, (lv == 4) ? 0.32 : 0.25, -0.05);
                    if (ci == 0 || ci == 4) Brass(tBar, bassMidi[ci] + 19, 0.19, 0.10);
                }
                if (lv >= 3)
                {
                    for (int k = 1; k < 4; k++) Pad(tBar, tBar + bar, N(tn[k] + 12), 0.030, -0.3 + k * 0.2);
                }
            }
        }

        // melody: four 8-bar periods starting at bar 0, then bar 36 after the break
        double[][] A = MelA();
        double[][] B = MelB();
        int[] starts = new int[] { 0, 8, 16, 24, 36 };
        if (withMelody)
        {
        for (int s = 0; s < starts.Length; s++)
        {
            double tG = starts[s] * bar;
            int lv = Level(starts[s]);
            double gain;
            int mode;
            if (lv <= 1) { gain = 0.88; mode = 0; }
            else if (lv == 2) { gain = 0.95; mode = 1; }
            else if (lv == 3) { gain = 1.0; mode = 1; }
            else { gain = 1.0; mode = 2; }
            Voice(tG, beat, A, mode, gain);
            Voice(tG + 4 * bar, beat, B, mode, gain);
        }
        }

        // final chord, ringing into the reverb tail
        double tEnd = 44 * bar;
        Brass(tEnd, 50, 0.36, -0.05);
        Brass(tEnd, 62, 0.24, 0.10);
        Dum(tEnd, 0.72);
        Pluck(tEnd, 3.2, N(50), 0.32, -0.2, 1.7, 10);
        Pluck(tEnd, 3.2, N(62), 0.26, 0.2, 1.7, 10);
        Flute(tEnd, 2.6, N(74), 0.22, 0.05, 0.0045);

        Reverb(0.19);
        Master(0.89, 0.55, 2.4);
    }

    public static void BuildScore()
    {
        Seed(0x5E6F7A8Bu);
        double beat = 60.0 / 92.0;
        double bar = 4.0 * beat;
        Alloc(6 * bar + 5.0);
        double endT = 6 * bar;

        Drone(0.0, endT, N(38), 0.034, -0.10, 0.13);
        Drone(0.0, endT, N(45), 0.018, 0.10, 0.13);

        int[] bass = new int[] { 38, 46, 41, 45, 38, 38 };
        int[][] tones = new int[][]
        {
            new int[]{50,53,57,62},
            new int[]{46,50,53,58},
            new int[]{53,57,60,65},
            new int[]{45,49,52,57},
            new int[]{50,53,57,62},
            new int[]{50,53,57,62}
        };
        for (int b = 0; b < 6; b++)
        {
            double tBar = b * bar;
            double amp = (b == 5) ? 0.20 : 0.15;
            for (int k = 0; k < 4; k++)
                Pluck(tBar, 1.6, N(tones[b][k]), amp * 0.8, -0.35 + k * 0.23, 1.0, 9);
            Brass(tBar, bass[b] + 12, (b == 5) ? 0.40 : 0.30, -0.05);
            Dum(tBar, (b == 5) ? 0.72 : 0.58);
            if (b >= 3) { Tek(tBar + bar * 0.5, 0.22); Tek(tBar + bar * 0.75, 0.20); }
            if (b >= 2) { Shk(tBar + bar * 0.375, 0.14); Shk(tBar + bar * 0.875, 0.14); }
        }

        Flute(0.25 * bar, 1.3, N(69), 0.24, 0.10, 0.0045);
        Flute(0.75 * bar, 1.3, N(74), 0.24, 0.10, 0.0045);
        Flute(1.25 * bar, 1.6, N(77), 0.26, 0.10, 0.0045);
        Flute(1.85 * bar, 2.4, N(81), 0.28, 0.10, 0.0045);
        Flute(4.0 * bar, 2.4, N(77), 0.24, 0.10, 0.0045);

        Reverb(0.21);
        Master(0.89, 0.35, 1.9);
    }

    // ---------- output ----------

    public static int WriteWav(string path)
    {
        int n = frames;
        int dataBytes = n * 4;
        using (FileStream fs = new FileStream(path, FileMode.Create, FileAccess.Write))
        using (BinaryWriter bw = new BinaryWriter(fs))
        {
            bw.Write((byte)0x52); bw.Write((byte)0x49); bw.Write((byte)0x46); bw.Write((byte)0x46);
            bw.Write((uint)(36 + dataBytes));
            bw.Write((byte)0x57); bw.Write((byte)0x41); bw.Write((byte)0x56); bw.Write((byte)0x45);
            bw.Write((byte)0x66); bw.Write((byte)0x6D); bw.Write((byte)0x74); bw.Write((byte)0x20);
            bw.Write((uint)16);
            bw.Write((ushort)1);
            bw.Write((ushort)2);
            bw.Write((uint)SR);
            bw.Write((uint)(SR * 4));
            bw.Write((ushort)4);
            bw.Write((ushort)16);
            bw.Write((byte)0x64); bw.Write((byte)0x61); bw.Write((byte)0x74); bw.Write((byte)0x61);
            bw.Write((uint)dataBytes);
            for (int i = 0; i < n * 2; i++)
            {
                double v = mix[i];
                if (v > 1.0) v = 1.0;
                if (v < -1.0) v = -1.0;
                bw.Write((short)Math.Round(v * 32767.0));
            }
        }
        return dataBytes;
    }

    // ---------- analysis ----------

    static int[] ReadPcm(string path, out int rate, out int channels)
    {
        byte[] b = File.ReadAllBytes(path);
        rate = 0; channels = 0;
        if (b.Length < 44) return null;
        int pos = 12;
        int dataOff = -1, dataLen = 0, bits = 0, fmt = 0;
        while (pos + 8 <= b.Length)
        {
            string id = Encoding.ASCII.GetString(b, pos, 4);
            int sz = (int)BitConverter.ToUInt32(b, pos + 4);
            if (id == "fmt ")
            {
                fmt = BitConverter.ToUInt16(b, pos + 8);
                channels = BitConverter.ToUInt16(b, pos + 10);
                rate = (int)BitConverter.ToUInt32(b, pos + 12);
                bits = BitConverter.ToUInt16(b, pos + 22);
            }
            else if (id == "data")
            {
                dataOff = pos + 8;
                dataLen = sz;
                if (dataOff + dataLen > b.Length) dataLen = b.Length - dataOff;
                break;
            }
            pos += 8 + sz + (sz % 2);
        }
        if (dataOff < 0 || fmt != 1 || bits != 16) return null;
        int count = dataLen / 2;
        if (count <= 0) return null;
        int[] s = new int[count];
        for (int i = 0; i < count; i++) s[i] = BitConverter.ToInt16(b, dataOff + i * 2);
        return s;
    }

    static void Fft(double[] re, double[] im)
    {
        int n = re.Length;
        int j = 0;
        for (int i = 1; i < n; i++)
        {
            int bit = n >> 1;
            while ((j & bit) != 0) { j ^= bit; bit >>= 1; }
            j ^= bit;
            if (i < j)
            {
                double t = re[i]; re[i] = re[j]; re[j] = t;
                t = im[i]; im[i] = im[j]; im[j] = t;
            }
        }
        for (int len = 2; len <= n; len <<= 1)
        {
            double ang = -6.283185307179586 / len;
            double wr = Math.Cos(ang), wi = Math.Sin(ang);
            for (int i = 0; i < n; i += len)
            {
                double cr = 1.0, ci = 0.0;
                for (int k = 0; k < len / 2; k++)
                {
                    int a = i + k, b2 = i + k + len / 2;
                    double xr = re[b2] * cr - im[b2] * ci;
                    double xi = re[b2] * ci + im[b2] * cr;
                    re[b2] = re[a] - xr; im[b2] = im[a] - xi;
                    re[a] += xr; im[a] += xi;
                    double ncr = cr * wr - ci * wi;
                    ci = cr * wi + ci * wr;
                    cr = ncr;
                }
            }
        }
    }

    public static double[] Bands(string path, out double peak, out double rms, out double dc, out double dur)
    {
        int rate, ch;
        int[] s = ReadPcm(path, out rate, out ch);
        peak = 0; rms = 0; dc = 0; dur = 0;
        if (s == null) return null;
        int nf = s.Length / ch;
        double sum = 0.0;
        for (int i = 0; i < s.Length; i++)
        {
            double v = s[i] / 32768.0;
            if (Math.Abs(v) > peak) peak = Math.Abs(v);
            sum += v * v;
            dc += v;
        }
        rms = Math.Sqrt(sum / s.Length);
        dc /= s.Length;
        dur = (double)nf / rate;

        int W = 32768;
        double[] bands = new double[6];
        double total = 0.0;
        for (int w = 0; w < 8; w++)
        {
            int start = (int)((double)w * (nf - W - 1) / 7.0);
            if (start < 0) start = 0;
            if (start + W > nf) break;
            double[] re = new double[W];
            double[] im = new double[W];
            for (int i = 0; i < W; i++)
            {
                double hann = 0.5 - 0.5 * Math.Cos(6.283185307179586 * i / (W - 1));
                re[i] = (s[(start + i) * ch] / 32768.0) * hann;
            }
            Fft(re, im);
            for (int k = 1; k < W / 2; k++)
            {
                double f = (double)k * rate / W;
                double mag = re[k] * re[k] + im[k] * im[k];
                int bi;
                if (f < 120.0) bi = 0;
                else if (f < 500.0) bi = 1;
                else if (f < 2000.0) bi = 2;
                else if (f < 6000.0) bi = 3;
                else if (f < 10000.0) bi = 4;
                else bi = 5;
                bands[bi] += mag;
                total += mag;
            }
        }
        if (total <= 0.0) total = 1.0;
        for (int i = 0; i < 6; i++) bands[i] = 100.0 * (bands[i] / total);
        return bands;
    }

    public static string Analyse(string path)
    {
        double pk, rms, dc, dur;
        double[] b = Bands(path, out pk, out rms, out dc, out dur);
        if (b == null) return "ERROR: not a 16-bit PCM WAV with data";
        StringBuilder sb = new StringBuilder();
        sb.Append("bytes=" + new FileInfo(path).Length);
        sb.Append(" dur=" + dur.ToString("F2") + "s");
        sb.Append(" peak=" + pk.ToString("F4"));
        sb.Append(" rms=" + rms.ToString("F4"));
        sb.Append(" crest=" + (rms > 1e-9 ? (pk / rms).ToString("F2") : "inf"));
        sb.Append(" dc=" + dc.ToString("E3"));
        sb.Append(" bands%: ");
        sb.Append("<120=" + b[0].ToString("F1") + " ");
        sb.Append("120-500=" + b[1].ToString("F1") + " ");
        sb.Append("500-2k=" + b[2].ToString("F1") + " ");
        sb.Append("2k-6k=" + b[3].ToString("F1") + " ");
        sb.Append("6k-10k=" + b[4].ToString("F1") + " ");
        sb.Append(">10k=" + b[5].ToString("F1"));
        return sb.ToString();
    }

    // Silence / DC detector. Returns the reason a file is unusable, or "".
    public static string WhyBad(string path)
    {
        double pk, rms, dc, dur;
        double[] b = Bands(path, out pk, out rms, out dc, out dur);
        if (b == null) return "not-pcm-with-data";
        if (pk < 0.02) return "peak-too-low";
        if (rms < 0.005) return "rms-too-low";
        if (Math.Abs(dc) > 0.02) return "dc-offset";
        return "";
    }

    // Mix-balance gate: catches the "all rumble, no sparkle" regression that a
    // naive peak/RMS check passes happily.
    public static string WhyMuddy(string path)
    {
        double pk, rms, dc, dur;
        double[] b = Bands(path, out pk, out rms, out dc, out dur);
        if (b == null) return "not-pcm-with-data";
        double low = b[0] + b[1];
        double high = b[3] + b[4] + b[5];
        if (low > 68.0) return "low-band-" + low.ToString("F1") + "%-over-68";
        if (high < 2.5) return "high-band-" + high.ToString("F1") + "%-under-2.5";
        return "";
    }

    // Pitch-salience probe. For each note of the theme, measures whether that
    // frequency has more energy in its time window than the chromatic
    // neighbours a semitone either side. If the melody were absent or buried,
    // the two would be indistinguishable (ratio ~1.0). This is the check that
    // distinguishes "a track exists" from "the tune is actually audible".
    public static string MelodyPresence(string path)
    {
        int rate, ch;
        int[] s = ReadPcm(path, out rate, out ch);
        if (s == null) return "ERROR: not pcm";
        int nf = s.Length / ch;

        double beat = 60.0 / 92.0;
        double bar = 4.0 * beat;
        int[] starts = new int[] { 0, 8, 16, 24, 36 };
        double[][] A = MelA();
        double[][] B = MelB();

        int W = 8192;
        int good = 0, tested = 0;
        double ratioSum = 0.0;

        for (int st = 0; st < starts.Length; st++)
        {
            for (int half = 0; half < 2; half++)
            {
                double[][] mel = (half == 0) ? A : B;
                double tG = starts[st] * bar + half * 4 * bar;
                for (int k = 0; k < mel.Length; k++)
                {
                    double tNote = tG + mel[k][0] * beat;
                    // sample the sustain, a little after the attack
                    int start = (int)((tNote + 0.06) * rate);
                    if (start < 0 || start + W > nf) continue;
                    double f0 = N(mel[k][1]);
                    if (f0 > rate * 0.10) continue;

                    double here = ToneEnergy(s, start, W, ch, rate, f0);
                    double below = ToneEnergy(s, start, W, ch, rate, f0 * Math.Pow(2.0, -1.0 / 12.0));
                    double above = ToneEnergy(s, start, W, ch, rate, f0 * Math.Pow(2.0, 1.0 / 12.0));
                    double side = (below + above) * 0.5;
                    if (side <= 1e-12) continue;
                    double r = here / side;
                    ratioSum += r;
                    tested++;
                    if (r > 1.35) good++;
                }
            }
        }
        if (tested == 0) return "ERROR: no notes sampled";
        double avg = ratioSum / tested;
        return "notes=" + tested + " present=" + good + " (" + (100.0 * good / tested).ToString("F0") + "%) avgSalience=" + avg.ToString("F2");
    }

    // Goertzel-style single-bin energy with a Hann window.
    static double ToneEnergy(int[] s, int start, int W, int ch, int rate, double f)
    {
        double w = 6.283185307179586 * f / rate;
        double cw = Math.Cos(w), sw = Math.Sin(w);
        double cr = 1.0, ci = 0.0;
        double re = 0.0, im = 0.0;
        for (int i = 0; i < W; i++)
        {
            double hann = 0.5 - 0.5 * Math.Cos(6.283185307179586 * i / (W - 1));
            double x = (s[(start + i) * ch] / 32768.0) * hann;
            re += x * cr;
            im += x * ci;
            double ncr = cr * cw - ci * sw;
            ci = cr * sw + ci * cw;
            cr = ncr;
        }
        return re * re + im * im;
    }

    public static string WhyQuietOpening(string path)
    {
        int rate, ch;
        int[] s = ReadPcm(path, out rate, out ch);
        if (s == null) return "not-pcm";
        int nf = s.Length / ch;
        int win = (int)(8.0 * rate);
        if (nf < win * 2) return "too-short";
        double rIn = 0.0, pkIn = 0.0;
        for (int i = 0; i < win; i++)
        {
            double v = s[i * ch] / 32768.0;
            rIn += v * v;
            if (Math.Abs(v) > pkIn) pkIn = Math.Abs(v);
        }
        rIn = Math.Sqrt(rIn / win);
        double rAll = 0.0;
        for (int i = 0; i < nf; i++)
        {
            double v = s[i * ch] / 32768.0;
            rAll += v * v;
        }
        rAll = Math.Sqrt(rAll / nf);
        if (rAll < 1e-9) return "silent";
        double ratio = rIn / rAll;
        if (ratio < 0.55) return "intro-" + ratio.ToString("F2") + "x-avg-under-0.55";
        return "";
    }

    // ---------- entry points ----------
    public static string RenderTheme(string path) { BuildTheme(); int n = WriteWav(path); return "wrote " + path + " data=" + n; }
    public static string RenderThemeNoMelody(string path) { BuildThemeNoMelody(); int n = WriteWav(path); return "wrote-nomel " + path + " data=" + n; }
    public static string RenderScore(string path) { BuildScore(); int n = WriteWav(path); return "wrote " + path + " data=" + n; }
}
'@

Add-Type -TypeDefinition $cs -Language CSharp

if (-not (Test-Path $OutDir)) { New-Item -ItemType Directory -Path $OutDir -Force | Out-Null }
$outFull = (Resolve-Path $OutDir).Path

$themePath = Join-Path $outFull 'UKR_Theme.wav'
$scorePath = Join-Path $outFull 'UKR_Score.wav'

Write-Output "== render =="
[UkrMusic]::RenderTheme($themePath)
[UkrMusic]::RenderScore($scorePath)

Write-Output ""
Write-Output "== analyse =="
Write-Output ("THEME " + [UkrMusic]::Analyse($themePath))
Write-Output ("SCORE " + [UkrMusic]::Analyse($scorePath))

Write-Output ""
Write-Output "== melody presence =="
Write-Output ("THEME " + [UkrMusic]::MelodyPresence($themePath))

Write-Output ""
Write-Output "== encode mp3 =="
# Retail music in this era is MP3 44100 stereo 192 kbps CBR (measured from
# Music.big: GLA_02.mp3 and End_GLA.mp3 both 192000 bps). Match it exactly so
# the mod presents no novel format to Miles.
$ff = 'C:\Users\libby\AppData\Local\Microsoft\WinGet\Packages\Gyan.FFmpeg_Microsoft.Winget.Source_8wekyb3d8bbwe\ffmpeg-9.1-full_build\bin\ffmpeg.exe'
$themeMp3 = Join-Path $outFull 'UKR_Theme.mp3'
$scoreMp3 = Join-Path $outFull 'UKR_Score.mp3'
if (Test-Path $ff) {
  foreach ($pair in @(@($themePath, $themeMp3), @($scorePath, $scoreMp3))) {
    $src = $pair[0]; $dst = $pair[1]
    & $ff -hide_banner -loglevel error -y -i $src -codec:a libmp3lame -b:a 192k -ar 44100 -ac 2 $dst 2>&1 | Out-String
    if (Test-Path $dst) {
      Write-Output ("MP3 " + (Split-Path $dst -Leaf) + " bytes=" + (Get-Item $dst).Length)
    } else {
      Write-Output ("MP3 FAILED for " + $src)
    }
  }
} else {
  Write-Output "ffmpeg not found at $ff -- MP3 stage skipped"
}

Write-Output ""
Write-Output "== gates =="
$fail = 0
foreach ($p in @(@('THEME', $themePath), @('SCORE', $scorePath))) {
  $n = $p[0]; $f = $p[1]
  $s = [UkrMusic]::WhyBad($f)
  if ($s -eq '') { Write-Output "$n silence/DC  PASS" } else { Write-Output "$n silence/DC  FAIL ($s)"; $fail++ }
  $m = [UkrMusic]::WhyMuddy($f)
  if ($m -eq '') { Write-Output "$n mix-balance PASS" } else { Write-Output "$n mix-balance FAIL ($m)"; $fail++ }
}
$q = [UkrMusic]::WhyQuietOpening($themePath)
if ($q -eq '') { Write-Output "THEME opening-level PASS (first 8 s is not the quietest part)" } else { Write-Output "THEME opening-level FAIL ($q)"; $fail++ }

if ($SelfTest) {
    Write-Output ""
    Write-Output "== selftest =="

    # helper: build a valid 1 s stereo 16-bit PCM wav from a sample generator
    $mk = {
      param([string]$path, [int]$mode)
      $n = 44100
      $data = New-Object byte[] ($n * 4)
      for ($i = 0; $i -lt $n; $i++) {
        $v = 0
        if ($mode -eq 1) { $v = 0 }
        elseif ($mode -eq 2) { $v = 10000 }
        elseif ($mode -eq 3) { $v = [int](12000 * [math]::Sin(6.283185307179586 * 440.0 * $i / 44100.0)) }
        $b = [BitConverter]::GetBytes([Int16]$v)
        $data[$i*4] = $b[0]; $data[$i*4+1] = $b[1]
        $data[$i*4+2] = $b[0]; $data[$i*4+3] = $b[1]
      }
      $ms = New-Object System.IO.MemoryStream
      $bw = New-Object System.IO.BinaryWriter($ms)
      $bw.Write([char[]]'RIFF'); $bw.Write([uint32](36 + $data.Length))
      $bw.Write([char[]]'WAVE'); $bw.Write([char[]]'fmt '); $bw.Write([uint32]16)
      $bw.Write([uint16]1); $bw.Write([uint16]2); $bw.Write([uint32]44100)
      $bw.Write([uint32]176400); $bw.Write([uint16]4); $bw.Write([uint16]16)
      $bw.Write([char[]]'data'); $bw.Write([uint32]$data.Length)
      $bw.Write($data)
      $bw.Flush()
      [System.IO.File]::WriteAllBytes($path, $ms.ToArray())
      $bw.Close(); $ms.Close()
    }

    # 1. digital silence must be rejected
    $f1 = Join-Path $outFull 'st-silence.wav'
    & $mk $f1 1
    $r = [UkrMusic]::WhyBad($f1)
    if ($r -eq 'peak-too-low') { Write-Output "PASS  silence rejected (peak-too-low)" }
    else { Write-Output "FAIL  silence not rejected (got '$r')"; $fail++ }

    # 2. DC-only file must be rejected
    $f2 = Join-Path $outFull 'st-dc.wav'
    & $mk $f2 2
    $r = [UkrMusic]::WhyBad($f2)
    if ($r -eq 'dc-offset') { Write-Output "PASS  DC file rejected (dc-offset)" }
    else { Write-Output "FAIL  DC file not rejected (got '$r')"; $fail++ }

    # 3. a clean 440 Hz tone must pass both gates (no false positive)
    $f3 = Join-Path $outFull 'st-tone.wav'
    & $mk $f3 3
    $r = [UkrMusic]::WhyBad($f3)
    if ($r -eq '') { Write-Output "PASS  440 Hz tone accepted" }
    else { Write-Output "FAIL  tone wrongly rejected ($r)"; $fail++ }

    # 4. determinism
    $t2 = Join-Path $outFull 'st-theme2.wav'
    [UkrMusic]::RenderTheme($t2) | Out-Null
    $h1 = (Get-FileHash $themePath -Algorithm SHA256).Hash
    $h2 = (Get-FileHash $t2 -Algorithm SHA256).Hash
    if ($h1 -eq $h2) { Write-Output "PASS  render deterministic ($h1)" }
    else { Write-Output "FAIL  render not deterministic"; $fail++ }

    # 5. the mud gate must actually fire on a bass-only file
    $f5 = Join-Path $outFull 'st-mud.wav'
    $n = 44100; $data = New-Object byte[] ($n * 4)
    for ($i = 0; $i -lt $n; $i++) {
      $v = [int](12000 * [math]::Sin(6.283185307179586 * 60.0 * $i / 44100.0))
      $b = [BitConverter]::GetBytes([Int16]$v)
      $data[$i*4] = $b[0]; $data[$i*4+1] = $b[1]; $data[$i*4+2] = $b[0]; $data[$i*4+3] = $b[1]
    }
    $ms = New-Object System.IO.MemoryStream
    $bw = New-Object System.IO.BinaryWriter($ms)
    $bw.Write([char[]]'RIFF'); $bw.Write([uint32](36 + $data.Length))
    $bw.Write([char[]]'WAVE'); $bw.Write([char[]]'fmt '); $bw.Write([uint32]16)
    $bw.Write([uint16]1); $bw.Write([uint16]2); $bw.Write([uint32]44100)
    $bw.Write([uint32]176400); $bw.Write([uint16]4); $bw.Write([uint16]16)
    $bw.Write([char[]]'data'); $bw.Write([uint32]$data.Length); $bw.Write($data)
    $bw.Flush(); [System.IO.File]::WriteAllBytes($f5, $ms.ToArray()); $bw.Close(); $ms.Close()
    $r = [UkrMusic]::WhyMuddy($f5)
    if ($r -ne '') { Write-Output "PASS  mud gate fires on 60 Hz sine ($r)" }
    else { Write-Output "FAIL  mud gate blind to bass-only file"; $fail++ }

    # 6. the melody probe must FAIL on a mix with the melody muted.
    #    Without this, "100% present" is an untested assertion.
    $nm = Join-Path $outFull 'st-nomel.wav'
    [UkrMusic]::RenderThemeNoMelody($nm) | Out-Null
    $withM = [UkrMusic]::MelodyPresence($themePath)
    $without = [UkrMusic]::MelodyPresence($nm)
    $pWith = 0; $pWithout = 0
    if ($withM -match 'present=(\d+)') { $pWith = [int]$Matches[1] }
    if ($without -match 'present=(\d+)') { $pWithout = [int]$Matches[1] }
    if ($pWith -gt ($pWithout + 40)) {
      Write-Output "PASS  melody probe discriminates (with=$pWith without=$pWithout)"
    } else {
      Write-Output "FAIL  melody probe blind (with=$pWith without=$pWithout)"; $fail++
    }

    Remove-Item $f1, $f2, $f3, $f5, $t2, $nm -ErrorAction SilentlyContinue
    Write-Output ""
    if ($fail -eq 0) { Write-Output "SELFTEST: PASS (0 failures)" } else { Write-Output "SELFTEST: $fail FAIL(S)" }
}
