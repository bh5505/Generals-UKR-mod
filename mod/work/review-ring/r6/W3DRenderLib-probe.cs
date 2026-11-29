// W3DRenderLib.cs - offline W3D rasterizer for B-07 (cameo renderer).
//
// Parses a W3D file (chunk framing identical to tools\W3DCore.ps1 / the repo's CCX dump tools)
// and rasterizes its meshes with a z-buffered, perspective-correct, bilinear-textured scan
// into an RGBA byte buffer. No game launch, deterministic, re-runnable.
//
// Chunk layout used (verified against CCXPassDump.ps1 / CCXUvDump.ps1 which load these exact files):
//   MESH 0x00 > MESH_HEADER3 0x1F (name@+8[16], container@+24[16], tris@+40, verts@+44)
//   MESH > 0x02 VERTEX positions  (12 bytes each, model space)
//   MESH > 0x20 TRIANGLES         (32 bytes each: 3 vertex u32 indices + extras)
//   MESH > 0x30 TEXTURES > 0x31 > 0x32 name
//   MESH > 0x38 MATERIAL_PASS > 0x48 TEXTURE_STAGE > 0x49 texture-id (single or per-face)
//                                           > 0x4A texcoords (8 bytes = u,v per vertex)
//   Meshes with no material pass are collision/aux geometry -> skipped, reported.
//
// Coordinate convention: Generals world, Z = up. Mesh vertices are model-space (rest pose).
using System;
using System.Collections.Generic;
using System.IO;
using System.Text;

namespace W3DRenderLib
{
    public class Mesh
    {
        public string Name = "";
        public string Container = "";
        public double[] X, Y, Z;       // file (bone-local for skins)
        public double[] WX, WY, WZ;    // world/model-space verts used for rendering
        public int[] A, B, C;
        public int[] FaceTex;          // texture-table index per face (-1 = none)
        public string[] TexNames;      // texture table
        public float[] U, V;           // texcoords per vertex (first textured pass)
        public int[] Bones;            // per-vertex bone index (0 = none/model space)
        public int HlodBone = -1;      // pivot index from the HLOD sub-object list (-1 = none)
        public bool Skinned = false;
        public bool Visible = true;
        public bool Textured = false;
        public double[] NX, NY, NZ;    // smoothly averaged per-vertex world normals (R04)
    }

    public class ModelData
    {
        public List<Mesh> Meshes = new List<Mesh>();
        public string Source = "";

        // hierarchy bind poses by name (a file can carry several 0x100 prototypes)
        public Dictionary<string, double[][]> Hierarchies = new Dictionary<string, double[][]>(StringComparer.OrdinalIgnoreCase);
        public string HierarchyName = "";

        // ANIMATION (0x200) poses, by anim name -> per-pivot local TRS override at frame 0.
        // Layout proven from data on UKRI1REBEL.w3d (2026-11-28): every channel satisfies
        //   12 + (last-first+1) * vlen * 4 == chunk size
        // with header [u16 firstFrame][u16 lastFrame][u16 vectorLen][u16 flags][u16 pivotIdx][u16 pad]
        // flagged vectors: X=quat(X,Y,Z,W at flags 0,1,2,6)  Y=quat(4,5,6,7)  Z=quat(8,9,10,11)
        //                   T=translation(12,13,14)          Q=quat(15..18)
        public Dictionary<string, double[][]> AnimPose = new Dictionary<string, double[][]>(StringComparer.OrdinalIgnoreCase);
        public List<string> AnimNames = new List<string>();
        // the bind-pose pivot data, kept so a pose can rebuild NodeWorld
        public int[] PivotParent;
        public double[] PivotPX, PivotPY, PivotPZ, PivotQX, PivotQY, PivotQZ, PivotQW;
        public string PivotHierName = "";
        // pivot names, in PIVOTS chunk order (for named pivot transforms)
        public string[] PivotNames;
        // when set, this replaces Hierarchies[HierarchyName] for skinning (an ANIMATION pose)
        public double[][] PosedWorld = null;

        // the active hierarchy: the one the HLOD names; otherwise the largest pivot count
        public double[][] NodeWorld
        {
            get
            {
                if (PosedWorld != null) return PosedWorld;
                if (Hierarchies.Count == 0) return null;
                if (HierarchyName != null && HierarchyName.Length > 0 && Hierarchies.ContainsKey(HierarchyName)) return Hierarchies[HierarchyName];
                double[][] best = null;
                foreach (KeyValuePair<string, double[][]> kv in Hierarchies)
                {
                    if (best == null || kv.Value.Length > best.Length) best = kv.Value;
                }
                return best;
            }
        }

        public static ModelData LoadW3D(string path)
        {
            return LoadW3DWithSkeleton(path, null);
        }

        // path: model file; skeletonPath: optional W3D carrying the 0x100 hierarchy the model
        // references (e.g. UIWRKR_SKL embedded in the base game's UIWrkr_CmBk.W3D).
        public static ModelData LoadW3DWithSkeleton(string path, string skeletonPath)
        {
            ModelData m = LoadW3DInternal(path);
            if (skeletonPath != null && File.Exists(skeletonPath))
            {
                ModelData skel = LoadW3DInternal(skeletonPath);
                // adopt the external skeleton's hierarchies (the model file has none of its own)
                foreach (KeyValuePair<string, double[][]> kv in skel.Hierarchies)
                {
                    if (!m.Hierarchies.ContainsKey(kv.Key)) m.Hierarchies[kv.Key] = kv.Value;
                }
            }
            m.ApplyHlodBones();
            m.ComputeWorldVerts();
            return m;
        }

        static ModelData LoadW3DInternal(string path)
        {
            byte[] b = File.ReadAllBytes(path);
            ModelData m = new ModelData();
            m.Source = Path.GetFileNameWithoutExtension(path);
            List<int[]> pendingAnims = new List<int[]>();
            int pos = 0;
            while (pos + 8 <= b.Length)
            {
                int cid, raw, size, hasSub;
                ChunkAt(b, pos, out cid, out raw, out size, out hasSub);
                int data = pos + 8, cend = data + size;
                if (cend > b.Length || size < 0) break;
                if (cid == 0x00 && hasSub != 0)
                {
                    Mesh me = ParseMesh(b, data, cend);
                    if (me != null) m.Meshes.Add(me);
                }
                else if (cid == 0x100 && hasSub != 0)
                {
                    m.ParseHierarchy(b, data, cend);
                }
                else if (cid == 0x200 && hasSub != 0)
                {
                    // collected after the hierarchy is known (ParseAnimations guards on that).
                    // Store the WHOLE chunk range: ParseAnimations walks it for the 0x200 child.
                    pendingAnims.Add(new int[] { pos, cend });
                }
                else if (cid == 0x700 && hasSub != 0)
                {
                    m.ParseHlod(b, data, cend);
                }
                pos = cend;
            }
            foreach (int[] pa in pendingAnims) m.ParseAnimations(b, pa[0], pa[1]);
            return m;
        }
        // HLOD 0x700: 0x701 header, 0x702 LOD array > 0x703 + 0x704 sub-objects.
        // 0x704 = 36B: BoneIndex u32 @+0, Name[32] @+4 (dotted "MODEL.MESH").
        public Dictionary<string, int> HlodBones = new Dictionary<string, int>(StringComparer.OrdinalIgnoreCase);

        public void ParseHlod(byte[] b, int start, int end)
        {
            List<int[]> kids = new List<int[]>();
            Children(b, start, end, kids);
            foreach (int[] k in kids)
            {
                if (k[0] == 0x701 && k[2] >= 40)
                {
                    HierarchyName = StrA(b, k[1] + 24, 16);
                }
                else if (k[0] == 0x702)
                {
                    List<int[]> l2 = new List<int[]>();
                    Children(b, k[1], k[1] + k[2], l2);
                    foreach (int[] k2 in l2)
                    {
                        if (k2[0] != 0x704 || k2[2] < 36) continue;
                        int bone = U32(b, k2[1]);
                        string nm = StrA(b, k2[1] + 4, 32);
                        int dot = nm.LastIndexOf('.');
                        string meshName = dot >= 0 ? nm.Substring(dot + 1) : nm;
                        if (!HlodBones.ContainsKey(meshName)) HlodBones[meshName] = bone;
                    }
                }
            }
        }

        // bind every mesh to its HLOD bone index (default -1 = no transform)
        public void ApplyHlodBones()
        {
            foreach (Mesh m in Meshes)
            {
                int bone;
                if (m.Name != null && HlodBones.TryGetValue(m.Name, out bone)) m.HlodBone = bone;
                else m.HlodBone = -1;
            }
        }

        // HIERARCHY 0x100: 0x101 header (36B: Version, Name[16], NumPivots, Center[12]),
        // 0x102 PIVOTS 60B each: Name[16] @+0, ParentIdx u32 @+16, T(3f) @+20, E(3f) @+32, Q(4f XYZW) @+44.
        // 0x103 PIVOT_FIXUPS ignored (identity for skin bones in these files).
        // Layout verified byte-for-byte against retail files (see mod\work\W3DStandalone-README.md).
        public void ParseHierarchy(byte[] b, int start, int end)
        {
            List<int[]> kids = new List<int[]>();
            Children(b, start, end, kids);
            string[] names = null;
            int[] parentIdx = null;
            double[] px = null, py = null, pz = null, qx = null, qy = null, qz = null, qw = null;
            string hierName = "";
            foreach (int[] k in kids)
            {
                if (k[0] == 0x101 && k[2] >= 36)
                {
                    hierName = StrA(b, k[1] + 4, 16);
                }
                else if (k[0] == 0x102)
                {
                    int n = k[2] / 60;
                    names = new string[n];
                    parentIdx = new int[n];
                    px = new double[n]; py = new double[n]; pz = new double[n];
                    qx = new double[n]; qy = new double[n]; qz = new double[n]; qw = new double[n];
                    for (int i = 0; i < n; i++)
                    {
                        int o = k[1] + i * 60;
                        names[i] = StrA(b, o, 16);
                        parentIdx[i] = U32(b, o + 16);
                        px[i] = F32(b, o + 20);
                        py[i] = F32(b, o + 24);
                        pz[i] = F32(b, o + 28);
                        qx[i] = F32(b, o + 44);   // quat stored X,Y,Z,W (identity = 0,0,0,1)
                        qy[i] = F32(b, o + 48);
                        qz[i] = F32(b, o + 52);
                        qw[i] = F32(b, o + 56);
                    }
                }
            }
            if (names == null) return;
            int nn = names.Length;
            // keep the bind-pose pivots: an animation pose rebuilds NodeWorld from these
            PivotParent = parentIdx;
            PivotNames = names;
            PivotPX = px; PivotPY = py; PivotPZ = pz;
            PivotQX = qx; PivotQY = qy; PivotQZ = qz; PivotQW = qw;
            PivotHierName = hierName;
            Hierarchies[hierName] = ChainWorld(parentIdx, px, py, pz, qx, qy, qz, qw);
        }

        // parent-chained world transforms from per-pivot local translation + quaternion
        public static double[][] ChainWorld(int[] parentIdx, double[] px, double[] py, double[] pz,
                                            double[] qx, double[] qy, double[] qz, double[] qw)
        {
            int nn = parentIdx.Length;
            double[][] local = new double[nn][];
            for (int i = 0; i < nn; i++)
            {
                double x = qx[i], y = qy[i], z = qz[i], w = qw[i];
                double xx = x * x, yy = y * y, zz = z * z;
                double r00 = 1 - 2 * (yy + zz), r01 = 2 * (x * y - z * w), r02 = 2 * (x * z + y * w);
                double r10 = 2 * (x * y + z * w), r11 = 1 - 2 * (xx + zz), r12 = 2 * (y * z - x * w);
                double r20 = 2 * (x * z - y * w), r21 = 2 * (y * z + x * w), r22 = 1 - 2 * (xx + yy);
                local[i] = new double[] { r00, r01, r02, px[i], r10, r11, r12, py[i], r20, r21, r22, pz[i] };
            }
            // chain to world (parentIdx == -1 or self for root)
            double[][] world = new double[nn][];
            for (int i = 0; i < nn; i++)
            {
                if (world[i] != null) continue;
                List<int> chain = new List<int>();
                int cur = i;
                int guard = 0;
                while (cur >= 0 && cur < nn && world[cur] == null && guard++ < nn + 2) { chain.Add(cur); cur = parentIdx[cur]; if (cur == i) break; }
                double[] acc = (cur >= 0 && cur < nn && world[cur] != null) ? world[cur]
                             : new double[] { 1, 0, 0, 0, 0, 1, 0, 0, 0, 0, 1, 0 };
                for (int ci = chain.Count - 1; ci >= 0; ci--)
                {
                    acc = Mul(acc, local[chain[ci]]);
                    world[chain[ci]] = acc;
                }
            }
            return world;
        }

        // ANIMATION 0x200: children 0x201 header (44B, same W3DFileHeader shape: Name[16] @+4,
        // HierarchyName[16] @+20, NumFrames u32 @+36, FrameRate u32 @+40) then 0x202/0x203 channels.
        // A channel header is 12B [u16 firstFrame][u16 lastFrame][u16 vectorLen][u16 flags]
        // [u16 pivotIdx][u16 pad], followed by (last-first+1) vectors of vectorLen floats.
        // Verified arithmetically on every channel of UKRI1REBEL.w3d (48 channels, 18 anims).
        // We read frame 0 only: a cameo needs a pose, not motion.
        public void ParseAnimations(byte[] b, int start, int end)
        {
            List<int[]> kids = new List<int[]>();
            Children(b, start, end, kids);
            foreach (int[] k in kids)
            {
                if (k[0] != 0x200) continue;
                // direct children of this ANIMATION
                List<int[]> akids = new List<int[]>();
                Children(b, k[1], k[1] + k[2], akids);
                string animName = "";
                foreach (int[] ak in akids) if (ak[0] == 0x201 && ak[2] >= 24) { animName = StrA(b, ak[1] + 4, 16); break; }
                if (animName.Length == 0) continue;
                if (PivotParent == null) continue;
                int np = PivotParent.Length;
                // ANIMATION values are DELTAS relative to the bind pose (established by
                // measurement, 2026-11-28): treating them as absolutes collapses every bone to
                // its local identity, which is why the first attempt rendered a shattered model.
                // Translation adds; rotation composes bind * delta.
                double[] tpx = (double[])PivotPX.Clone(), tpy = (double[])PivotPY.Clone(), tpz = (double[])PivotPZ.Clone();
                double[] tqx = new double[np], tqy = new double[np], tqz = new double[np], tqw = new double[np];
                for (int pi = 0; pi < np; pi++) { tqx[pi] = PivotQX[pi]; tqy[pi] = PivotQY[pi]; tqz[pi] = PivotQZ[pi]; tqw[pi] = PivotQW[pi]; }
                bool[] qTouched = new bool[np];
                double[] aqx = new double[np], aqy = new double[np], aqz = new double[np], aqw = new double[np];
                for (int pi = 0; pi < np; pi++) { aqx[pi] = 0; aqy[pi] = 0; aqz[pi] = 0; aqw[pi] = 1; }
                bool touched = false;
                foreach (int[] ak in akids)
                {
                    if (ak[0] != 0x202) continue;
                    int o = ak[1];
                    int first = b[o] | (b[o + 1] << 8);
                    int last = b[o + 2] | (b[o + 3] << 8);
                    int vlen = b[o + 4] | (b[o + 5] << 8);
                    int flags = b[o + 6] | (b[o + 7] << 8);
                    int piv = b[o + 8] | (b[o + 9] << 8);
                    int frames = last - first + 1;
                    if (frames <= 0 || vlen <= 0 || piv < 0 || piv >= np) continue;
                    if (12 + frames * vlen * 4 != ak[2]) continue;   // layout guard: never guess
                    int fbase = o + 12;                              // frame 0
                    // Flag values are a COMPONENT KIND, not a bitmask (verified from data:
                    // flags 0/1/2 carry 1 float = translation X/Y/Z; flags 6 carries 4 floats
                    // forming a unit quaternion x,y,z,w - norm 1.000 measured on the rebel skin).
                    if (flags == 0 && vlen >= 1) { tpx[piv] = PivotPX[piv] + F32(b, fbase); touched = true; }
                    else if (flags == 1 && vlen >= 1) { tpy[piv] = PivotPY[piv] + F32(b, fbase); touched = true; }
                    else if (flags == 2 && vlen >= 1) { tpz[piv] = PivotPZ[piv] + F32(b, fbase); touched = true; }
                    else if (flags >= 3 && vlen >= 4)
                    {
                        aqx[piv] = F32(b, fbase + 0); aqy[piv] = F32(b, fbase + 4);
                        aqz[piv] = F32(b, fbase + 8); aqw[piv] = F32(b, fbase + 12);
                        qTouched[piv] = true; touched = true;
                    }
                }
                // compose bind * delta for every rotated pivot (Hamilton product, normalised)
                for (int pi = 0; pi < np; pi++)
                {
                    if (!qTouched[pi]) continue;
                    double ax = PivotQX[pi], ay = PivotQY[pi], az = PivotQZ[pi], aw = PivotQW[pi];
                    double bx = aqx[pi], by = aqy[pi], bz = aqz[pi], bw = aqw[pi];
                    double qx = aw * bx + ax * bw + ay * bz - az * by;
                    double qy = aw * by - ax * bz + ay * bw + az * bx;
                    double qz = aw * bz + ax * by - ay * bx + az * bw;
                    double qw = aw * bw - ax * bx - ay * by - az * bz;
                    double l = Math.Sqrt(qx * qx + qy * qy + qz * qz + qw * qw);
                    if (l < 1e-9) { qx = 0; qy = 0; qz = 0; qw = 1; } else { qx /= l; qy /= l; qz /= l; qw /= l; }
                    tqx[pi] = qx; tqy[pi] = qy; tqz[pi] = qz; tqw[pi] = qw;
                }
                if (!touched) continue;
                AnimPose[animName] = ChainWorld(PivotParent, tpx, tpy, tpz, tqx, tqy, tqz, tqw);
                AnimNames.Add(animName);
            }
        }

        static double[] Mul(double[] a, double[] c)  // 4x3 row-major: a * c
        {
            double[] r = new double[12];
            for (int row = 0; row < 3; row++)
            {
                for (int col = 0; col < 3; col++)
                {
                    r[row * 4 + col] = a[row * 4] * c[col] + a[row * 4 + 1] * c[4 + col] + a[row * 4 + 2] * c[8 + col];
                }
                r[row * 4 + 3] = a[row * 4] * c[3] + a[row * 4 + 1] * c[7] + a[row * 4 + 2] * c[11] + a[row * 4 + 3];
            }
            return r;
        }

        // produce world-space verts:
        //  - skinned meshes: per-vertex bind transform from the hierarchy (bone index in 0x0E)
        //  - other meshes with an HLOD bone: one bind transform for the whole mesh
        //  - the rest: file coords are already model space
        public void ComputeWorldVerts()
        {
            foreach (Mesh m in Meshes)
            {
                if (m.X == null) continue;
                int n = m.X.Length;
                m.WX = new double[n]; m.WY = new double[n]; m.WZ = new double[n];
                if (m.Skinned && m.Bones != null && NodeWorld != null)
                {
                    for (int i = 0; i < n; i++)
                    {
                        int bi = m.Bones[i];
                        ApplyBone(m, i, bi);
                    }
                }
                else if (m.HlodBone >= 0 && NodeWorld != null && m.HlodBone < NodeWorld.Length)
                {
                    double[] M = NodeWorld[m.HlodBone];
                    for (int i = 0; i < n; i++)
                    {
                        m.WX[i] = M[0] * m.X[i] + M[1] * m.Y[i] + M[2] * m.Z[i] + M[3];
                        m.WY[i] = M[4] * m.X[i] + M[5] * m.Y[i] + M[6] * m.Z[i] + M[7];
                        m.WZ[i] = M[8] * m.X[i] + M[9] * m.Y[i] + M[10] * m.Z[i] + M[11];
                    }
                }
                else
                {
                    for (int i = 0; i < n; i++) { m.WX[i] = m.X[i]; m.WY[i] = m.Y[i]; m.WZ[i] = m.Z[i]; }
                }
            }
        }

        void ApplyBone(Mesh m, int i, int bi)
        {
            double[] M = (bi >= 0 && NodeWorld != null && bi < NodeWorld.Length) ? NodeWorld[bi] : null;
            if (M == null)
            {
                m.WX[i] = m.X[i]; m.WY[i] = m.Y[i]; m.WZ[i] = m.Z[i];
            }
            else
            {
                m.WX[i] = M[0] * m.X[i] + M[1] * m.Y[i] + M[2] * m.Z[i] + M[3];
                m.WY[i] = M[4] * m.X[i] + M[5] * m.Y[i] + M[6] * m.Z[i] + M[7];
                m.WZ[i] = M[8] * m.X[i] + M[9] * m.Y[i] + M[10] * m.Z[i] + M[11];
            }
        }

        // Computes smoothly-averaged per-vertex world normals. Hard per-face normals make a
        // low-poly donor mesh read as a stack of flat tiles ("boxy shapes"); averaging over the
        // faces that share a vertex gives the rounded read retail cameos have.
        public void ComputeVertexNormals()
        {
            foreach (Mesh m in Meshes)
            {
                if (m.X == null || m.A == null) continue;
                int n = m.X.Length;
                m.NX = new double[n]; m.NY = new double[n]; m.NZ = new double[n];
                int nt = m.A.Length;
                for (int i = 0; i < nt; i++)
                {
                    int a = m.A[i], b = m.B[i], c = m.C[i];
                    if (a < 0 || a >= n || b < 0 || b >= n || c < 0 || c >= n) continue;
                    double vax = m.WX[b] - m.WX[a], vay = m.WY[b] - m.WY[a], vaz = m.WZ[b] - m.WZ[a];
                    double vbx = m.WX[c] - m.WX[a], vby = m.WY[c] - m.WY[a], vbz = m.WZ[c] - m.WZ[a];
                    double nx = vay * vbz - vaz * vby, ny = vaz * vbx - vax * vbz, nz = vax * vby - vay * vbx;
                    // area-weighted accumulation (unnormalised cross product does this naturally)
                    m.NX[a] += nx; m.NY[a] += ny; m.NZ[a] += nz;
                    m.NX[b] += nx; m.NY[b] += ny; m.NZ[b] += nz;
                    m.NX[c] += nx; m.NY[c] += ny; m.NZ[c] += nz;
                }
                for (int i = 0; i < n; i++)
                {
                    double l = Math.Sqrt(m.NX[i] * m.NX[i] + m.NY[i] * m.NY[i] + m.NZ[i] * m.NZ[i]);
                    if (l < 1e-12) { m.NX[i] = 0; m.NY[i] = 0; m.NZ[i] = 1; }
                    else { m.NX[i] /= l; m.NY[i] /= l; m.NZ[i] /= l; }
                }
            }
        }

        static void ChunkAt(byte[] b, int p, out int cid, out int raw, out int size, out int hasSub)
        {
            cid = b[p] | (b[p + 1] << 8) | (b[p + 2] << 16) | (b[p + 3] << 24);
            raw = b[p + 4] | (b[p + 5] << 8) | (b[p + 6] << 16) | (b[p + 7] << 24);
            size = raw & 0x7FFFFFFF;
            hasSub = (raw & unchecked((int)0x80000000)) != 0 ? 1 : 0;
        }

        static string StrA(byte[] b, int o, int n)
        {
            int e = o;
            int lim = o + n;
            if (lim > b.Length) lim = b.Length;
            while (e < lim && b[e] != 0) e++;
            if (e <= o) return "";
            return Encoding.ASCII.GetString(b, o, e - o);
        }

        static int U32(byte[] b, int o) { return b[o] | (b[o + 1] << 8) | (b[o + 2] << 16) | (b[o + 3] << 24); }
        static float F32(byte[] b, int o) { return BitConverter.ToSingle(b, o); }

        // iterate direct children of [start,end)
        static void CollectChildren(byte[] b, int start, int end, List<int[]> outKids)
        {
            Children(b, start, end, outKids);
        }

        static void Children(byte[] b, int start, int end, List<int[]> outKids)
        {
            int p = start;
            while (p + 8 <= end)
            {
                int cid, raw, size, hasSub;
                ChunkAt(b, p, out cid, out raw, out size, out hasSub);
                int data = p + 8, cend = data + size;
                if (cend > end || cend <= p) break;
                outKids.Add(new int[] { cid, data, size, hasSub });
                p = cend;
            }
        }

        static Mesh ParseMesh(byte[] b, int start, int end)
        {
            List<int[]> kids = new List<int[]>();
            Children(b, start, end, kids);
            Mesh me = new Mesh();
            int nTris = 0, nVerts = 0;
            List<int> ia = new List<int>(), ib = new List<int>(), ic = new List<int>();
            List<string> texNames = new List<string>();
            int[] faceTex = null;
            int[] passTexId = null;
            float[] uvx = null, uvy = null;
            bool haveUv = false;
            int passCount = 0;

            foreach (int[] k in kids)
            {
                int cid = k[0], d = k[1], s = k[2], hs = k[3];
                if (cid == 0x1F && s >= 108)
                {
                    me.Name = StrA(b, d + 8, 16);
                    me.Container = StrA(b, d + 24, 16);
                    nTris = U32(b, d + 40);
                    nVerts = U32(b, d + 44);
                }
                else if (cid == 0x02)
                {
                    int n = s / 12;
                    me.X = new double[n]; me.Y = new double[n]; me.Z = new double[n];
                    for (int i = 0; i < n; i++)
                    {
                        me.X[i] = F32(b, d + i * 12);
                        me.Y[i] = F32(b, d + i * 12 + 4);
                        me.Z[i] = F32(b, d + i * 12 + 8);
                    }
                }
                else if (cid == 0x0E)
                {
                    int n = s / 8;
                    int[] bones = new int[n];
                    for (int i = 0; i < n; i++) bones[i] = U32(b, d + i * 8);
                    me.Bones = bones;
                    me.Skinned = true;
                }
                else if (cid == 0x20)
                {
                    int n = s / 32;
                    for (int i = 0; i < n; i++)
                    {
                        ia.Add(U32(b, d + i * 32));
                        ib.Add(U32(b, d + i * 32 + 4));
                        ic.Add(U32(b, d + i * 32 + 8));
                    }
                }
                else if (cid == 0x30 && hs != 0)
                {
                    // TEXTURES > 0x31 > 0x32 name
                    List<int[]> l1 = new List<int[]>();
                    Children(b, d, d + s, l1);
                    foreach (int[] k1 in l1)
                    {
                        if (k1[0] != 0x31) continue;
                        List<int[]> l2 = new List<int[]>();
                        Children(b, k1[1], k1[1] + k1[2], l2);
                        foreach (int[] k2 in l2)
                            if (k2[0] == 0x32) texNames.Add(StrA(b, k2[1], k2[2]));
                    }
                }
                else if (cid == 0x38 && hs != 0)
                {
                    passCount++;
                    if (passCount > 1) continue;   // first pass wins
                    List<int[]> l1 = new List<int[]>();
                    Children(b, d, d + s, l1);
                    foreach (int[] k1 in l1)
                    {
                        if (k1[0] != 0x48) continue;
                        List<int[]> l2 = new List<int[]>();
                        Children(b, k1[1], k1[1] + k1[2], l2);
                        foreach (int[] k2 in l2)
                        {
                            if (k2[0] == 0x49)
                            {
                                int n = k2[2] / 4;
                                passTexId = new int[n];
                                for (int i = 0; i < n; i++) passTexId[i] = U32(b, k2[1] + i * 4);
                            }
                            else if (k2[0] == 0x4A && !haveUv)
                            {
                                int n = k2[2] / 8;
                                uvx = new float[n]; uvy = new float[n];
                                for (int i = 0; i < n; i++)
                                {
                                    uvx[i] = F32(b, k2[1] + i * 8);
                                    uvy[i] = F32(b, k2[1] + i * 8 + 4);
                                }
                                haveUv = true;
                            }
                        }
                    }
                }
            }

            me.A = ia.ToArray(); me.B = ib.ToArray(); me.C = ic.ToArray();
            me.TexNames = texNames.ToArray();
            me.U = uvx; me.V = uvy;

            if (me.X == null || me.X.Length == 0 || me.A == null || me.A.Length == 0) return null;

            // per-face texture id
            if (passTexId != null)
            {
                int n = me.A.Length;
                faceTex = new int[n];
                for (int i = 0; i < n; i++)
                    faceTex[i] = (i < passTexId.Length) ? passTexId[i] : 0;
                me.FaceTex = faceTex;
                me.Textured = texNames.Count > 0;
            }

            if (nTris > 0 && me.A.Length != nTris)
            {
                // keep what we parsed; note in name for the report
                me.Name = me.Name + "?tris=" + me.A.Length + "/" + nTris;
            }
            return me;
        }

        // diagnostic: world translations of hierarchy nodes (one per line)
        public string DebugNodes()
        {
            if (NodeWorld == null) return "NO HIERARCHY";
            StringBuilder sb = new StringBuilder();
            for (int i = 0; i < NodeWorld.Length; i++)
            {
                double[] M = NodeWorld[i];
                sb.AppendLine(i + " T=(" + M[3].ToString("F2") + "," + M[7].ToString("F2") + "," + M[11].ToString("F2") + ")");
            }
            return sb.ToString();
        }

        public void Append(ModelData other, double dx, double dy, double dz)
        {
            // bake the extra model's own bind pose into world-space verts first, so the
            // combined model never re-deforms it with the primary model's hierarchy
            other.ComputeWorldVerts();
            foreach (Mesh m in other.Meshes)
            {
                if (m.WX == null) continue;
                double[] x = new double[m.WX.Length];
                double[] y = new double[m.WX.Length];
                double[] z = new double[m.WX.Length];
                for (int i = 0; i < m.WX.Length; i++)
                {
                    x[i] = m.WX[i] + dx; y[i] = m.WY[i] + dy; z[i] = m.WZ[i] + dz;
                }
                Mesh c = new Mesh();
                c.Name = m.Name; c.Container = m.Container; c.X = x; c.Y = y; c.Z = z;
                c.WX = x; c.WY = y; c.WZ = z;
                c.A = m.A; c.B = m.B; c.C = m.C; c.FaceTex = m.FaceTex; c.TexNames = m.TexNames;
                c.U = m.U; c.V = m.V; c.Textured = m.Textured;
                c.Skinned = false; c.Bones = null;
                Meshes.Add(c);
            }
        }

        public void HideMeshes(string hideList)
        {
            if (hideList == null || hideList.Trim().Length == 0) return;
            string[] toks = hideList.Split(new char[] { ' ', '\t', ',' }, StringSplitOptions.RemoveEmptyEntries);
            foreach (string tok in toks)
            {
                string t = tok.Trim();
                int dot = t.LastIndexOf('.');
                if (dot >= 0) t = t.Substring(dot + 1);
                t = t.ToUpperInvariant();
                foreach (Mesh m in Meshes)
                {
                    if (m.Name != null && m.Name.ToUpperInvariant().StartsWith(t))
                        m.Visible = false;
                }
            }
        }
    }

    public class RenderSpec
    {
        public string ModelPath = "";
        public string SkeletonPath = "";
        public string TexDir = "";
        public string HideList = "";
        public string ExtraModels = "";      // "path@dx,dy,dz|path2@..." composed models (mob)
        public double AzimuthDeg = 200.0;    // camera bearing: 180 = due south of subject
        public double ElevationDeg = 33.0;
        public double FillRatio = 0.86;      // fraction of the frame the subject spans
        public double HorizonFrac = 0.55;    // background horizon height
        public double TargetBiasFrac = 0.0;  // vertical framing bias, +down / -up (fraction of H)
        public double Amb = 0.42;
        public double KeyS = 0.62;
        public double FillS = 0.22;
        public double Cap = 200.0;           // highlight cap
        public double ShadowStrength = 0.30;
        public int FlipV = 0;                // 1 = sample v as 1-v (TGA bottom-up UV convention)
        public string MeshFilter = "";       // render only meshes whose name contains this (debug)
        public double Sharpen = 0.0;         // unsharp amount (0 = off), applied to the render buffer
        public int Outline = 0;              // 1 = dark silhouette outline (2px at render size)
        public string Scene = "dusk";        // background scene: dusk | cool | olive
        public double RimS = 0.0;            // rim light strength (0 = off)
        public double SceneSeed = 0.0;       // offsets the terrain noise so no two cells share a background
        public double FocalScale = 3.2;      // camera distance in bbox half-diagonals (higher = flat/telephoto)
        public int SmoothShade = 0;          // 1 = per-vertex averaged normals (kills the faceted look)
        public double GroundBlur = 0.0;      // 0..1 backdrop detail damping (0 = current noisy terrain)
        public double BgTone = 0.0;          // 0 = legacy sky+ground; 1 = neutral non-repeating plate
        public string PoseName = "";         // ANIMATION to pose at frame 0 ("" = bind pose)
        public int MaskOut = 0;              // 1 = emit an exact silhouette mask (white=subject)
        public int ShadeBands = 0;           // 0 = textured; N>0 = quantise lighting into N value bands
        public double UpBias = 0.0;          // extra lighting weight on world-up-facing surfaces
        public double SpecS = 0.0;           // specular strength (cockpit glass / polished metal catch)
        public double SpecPow = 22.0;        // specular exponent
        public double DesatK = 0.30;         // how far banded values are pulled toward neutral
        public double BaseVal = 92.0;        // texture-mean target in 0-255 (banded value model)
        // Pivot rotation: "PIVOTNAME=axis,degrees;..." applied to that pivot's LOCAL transform
        // before the chain. This is how a real mechanism is posed without an animation - e.g. the
        // HIMARS launcher raised, which is the only way that vehicle reads at 60x48.
        public string PivotRots = "";
        public int DebugMode = 0;            // 1 = paint (u,v,face-normal-z) debug colours
        public int W = 240, H = 192;         // render size (use 2x target, downsample outside)
    }

    public class RenderResult
    {
        public int W, H;
        public byte[] Px;                    // top-down RGBA
        public string Notes = "";
        public int Faces = 0, FacesSkipped = 0, MeshesUsed = 0, MeshesSkipped = 0;
        public int TexturesMissing = 0;
        public string MissingList = "";
        public double MinLum = 0, MaxLum = 0;
    }

    public static class Renderer
    {
        class Tex
        {
            public int W, H;
            public byte[] Data;              // top-down BGRA
        }

        static Tex LoadTgaFile(string path)
        {
            byte[] b = File.ReadAllBytes(path);
            int idLen = b[0], cmType = b[1], ctype = b[2];
            int w = b[12] | (b[13] << 8);
            int h = b[14] | (b[15] << 8);
            int bpp = b[16], desc = b[17];
            if (ctype != 2 || (bpp != 32 && bpp != 24)) throw new InvalidDataException("unsupported TGA type " + ctype + " bpp " + bpp + " in " + path);
            int off = 18 + idLen;
            if (cmType != 0) off += ((b[5] | (b[6] << 8)) * ((b[7] + 7) / 8));
            bool originTop = (desc & 0x20) != 0;
            int bytes = (bpp / 8);
            Tex t = new Tex(); t.W = w; t.H = h; t.Data = new byte[w * h * 4];
            int stride = w * bytes;
            for (int y = 0; y < h; y++)
            {
                int fy = originTop ? y : (h - 1 - y);
                int src = off + y * stride;
                if (src + stride > b.Length) break;
                int dst = fy * w * 4;
                for (int x = 0; x < w; x++)
                {
                    t.Data[dst + x * 4 + 0] = b[src + x * bytes + 2];
                    t.Data[dst + x * 4 + 1] = b[src + x * bytes + 1];
                    t.Data[dst + x * 4 + 2] = b[src + x * bytes + 0];
                    t.Data[dst + x * 4 + 3] = bytes >= 4 ? b[src + x * bytes + 3] : (byte)255;
                }
            }
            return t;
        }

        class TexCache
        {
            public string Dir;
            public Dictionary<string, string> Index = new Dictionary<string, string>(StringComparer.OrdinalIgnoreCase);
            public Dictionary<string, Tex> Loaded = new Dictionary<string, Tex>(StringComparer.OrdinalIgnoreCase);
            public List<string> Missing = new List<string>();
            public TexCache(string dir)
            {
                Dir = dir;
                if (Directory.Exists(dir))
                    foreach (string f in Directory.GetFiles(dir, "*.tga"))
                        Index[Path.GetFileName(f)] = f;
            }
            public Tex Get(string name)
            {
                if (name == null || name.Length == 0) return null;
                string k = Path.GetFileName(name);
                Tex t;
                if (Loaded.TryGetValue(k, out t)) return t;
                string p;
                if (!Index.TryGetValue(k, out p))
                {
                    if (!Missing.Contains(k)) Missing.Add(k);
                    return null;
                }
                t = LoadTgaFile(p);
                Loaded[k] = t;
                return t;
            }
        }

        // 2x2 box downsample: 2W x 2H RGBA top-down -> W x H
        public static byte[] Downsample2x(byte[] src, int w2, int h2)
        {
            int w = w2 / 2, h = h2 / 2;
            byte[] dst = new byte[w * h * 4];
            for (int y = 0; y < h; y++)
            {
                for (int x = 0; x < w; x++)
                {
                    int o = ((2 * y) * w2 + (2 * x)) * 4;
                    int o1 = o + 4;
                    int o2 = o + w2 * 4;
                    int o3 = o2 + 4;
                    int oi = (y * w + x) * 4;
                    for (int k = 0; k < 4; k++)
                        dst[oi + k] = (byte)((src[o + k] + src[o1 + k] + src[o2 + k] + src[o3 + k] + 2) >> 2);
                }
            }
            return dst;
        }

        // diagnostic: load a TGA through the same loader path and return its RGBA buffer
        public static byte[] DebugLoadTga(string path, out int w, out int h)
        {
            Tex t = LoadTgaFile(path);
            w = t.W; h = t.H;
            return t.Data;
        }

        public static void WriteTga(string path, int w, int h, byte[] pxTopDown)
        {
            byte[] hdr = new byte[18];
            hdr[2] = 2; hdr[12] = (byte)(w & 0xFF); hdr[13] = (byte)((w >> 8) & 0xFF);
            hdr[14] = (byte)(h & 0xFF); hdr[15] = (byte)((h >> 8) & 0xFF);
            hdr[16] = 32; hdr[17] = 0x08;
            byte[] outb = new byte[18 + w * h * 4];
            Buffer.BlockCopy(hdr, 0, outb, 0, 18);
            for (int y = 0; y < h; y++)
            {
                int srcRow = (h - 1 - y) * w * 4;
                int dstRow = 18 + y * w * 4;
                for (int x = 0; x < w; x++)
                {
                    outb[dstRow + x * 4 + 0] = pxTopDown[srcRow + x * 4 + 2];
                    outb[dstRow + x * 4 + 1] = pxTopDown[srcRow + x * 4 + 1];
                    outb[dstRow + x * 4 + 2] = pxTopDown[srcRow + x * 4 + 0];
                    outb[dstRow + x * 4 + 3] = 255;
                }
            }
            File.WriteAllBytes(path, outb);
        }

        // 2-octave value noise for terrain texture (deterministic, tileable enough for cells)
        static uint Hash2(int x, int y)
        {
            uint h = (uint)(x * 374761393 + y * 668265263);
            h = (h ^ (h >> 13)) * 1274126177u;
            return h ^ (h >> 16);
        }
        static double VNoise(double x, double y)
        {
            int xi = (int)Math.Floor(x), yi = (int)Math.Floor(y);
            double fx = x - xi, fy = y - yi;
            double a = Hash2(xi, yi) % 65536 / 65535.0;
            double b = Hash2(xi + 1, yi) % 65536 / 65535.0;
            double c = Hash2(xi, yi + 1) % 65536 / 65535.0;
            double d = Hash2(xi + 1, yi + 1) % 65536 / 65535.0;
            double u = fx * fx * (3 - 2 * fx), v = fy * fy * (3 - 2 * fy);
            return a * (1 - u) * (1 - v) + b * u * (1 - v) + c * (1 - u) * v + d * u * v;
        }

        // lambert+ambient+fill+rim evaluation for one normal (R04: shared by flat and smooth paths)
        static double ShadeAt(double nx, double ny, double nz, double flip,
                              double kx, double ky, double kz,
                              double gx, double gy, double gz,
                              double mx, double my, double mz, RenderSpec s)
        {
            nx *= flip; ny *= flip; nz *= flip;
            double sh = s.Amb + s.KeyS * Math.Max(0, nx * kx + ny * ky + nz * kz)
                             + s.FillS * Math.Max(0, nx * gx + ny * gy + nz * gz)
                             + s.RimS * Math.Max(0, nx * mx + ny * my + nz * mz);
            if (sh > 1.12) sh = 1.12;
            if (sh < 0) sh = 0;
            return sh;
        }

        public static RenderResult Run(RenderSpec s)
        {
            RenderResult r = new RenderResult();
            r.W = s.W; r.H = s.H;
            int W = s.W, H = s.H;
            ModelData model = ModelData.LoadW3DWithSkeleton(s.ModelPath, s.SkeletonPath);
            if (s.MeshFilter != null && s.MeshFilter.Length > 0)
            {
                string mf = s.MeshFilter.ToUpperInvariant();
                foreach (Mesh mm in model.Meshes)
                {
                    if (mm.Name == null || !mm.Name.ToUpperInvariant().Contains(mf)) mm.Visible = false;
                }
            }
            if (s.ExtraModels != null && s.ExtraModels.Length > 0)
            {
                string[] parts = s.ExtraModels.Split(new char[] { '|' }, StringSplitOptions.RemoveEmptyEntries);
                foreach (string part in parts)
                {
                    string pp = part.Trim();
                    if (pp.IndexOf('\\') < 0 && pp.IndexOf('/') < 0 && pp.IndexOf('@') < 0)
                    {
                        // bare word: a mesh filter (render only meshes whose name contains it)
                        s.MeshFilter = (s.MeshFilter != null && s.MeshFilter.Length > 0) ? (s.MeshFilter + " " + pp) : pp;
                        continue;
                    }
                    string pth = pp; double dx = 0, dy = 0, dz = 0;
                    int at = pp.IndexOf('@');
                    if (at >= 0)
                    {
                        pth = pp.Substring(0, at);
                        string[] c = pp.Substring(at + 1).Split(',');
                        if (c.Length >= 3)
                        {
                            double.TryParse(c[0], out dx);
                            double.TryParse(c[1], out dy);
                            double.TryParse(c[2], out dz);
                        }
                    }
                    ModelData extra = ModelData.LoadW3DWithSkeleton(pth, s.SkeletonPath);
                    model.Append(extra, dx, dy, dz);
                    r.Notes += "+extra:" + Path.GetFileNameWithoutExtension(pth) + " ";
                }
            }
            model.HideMeshes(s.HideList);
            // ---- named pivot rotation (mechanism posing: launcher raised, turret traversed)
            if (!string.IsNullOrEmpty(s.PivotRots) && model.PivotParent != null)
            {
                string[] specs = s.PivotRots.Split(new char[] { ';' }, StringSplitOptions.RemoveEmptyEntries);
                foreach (string sp3 in specs)
                {
                    int eq = sp3.IndexOf('=');
                    if (eq <= 0) continue;
                    string pn = sp3.Substring(0, eq).Trim();
                    string[] av = sp3.Substring(eq + 1).Split(',');
                    if (av.Length < 2) continue;
                    string axis = av[0].Trim().ToLowerInvariant();
                    double deg2;
                    if (!double.TryParse(av[1], out deg2)) continue;
                    int pi2 = -1;
                    for (int i = 0; i < model.PivotNames.Length; i++)
                        if (string.Compare(model.PivotNames[i], pn, true) == 0) { pi2 = i; break; }
                    if (pi2 < 0) { r.Notes += "pivot-not-found:" + pn + " "; continue; }
                    // rotate the pivot's local orientation: q_local = qRot * q_bind
                    double hr = deg2 * Math.PI / 180.0 * 0.5;
                    double sx2 = Math.Sin(hr), cx2 = Math.Cos(hr);
                    double rx2 = 0, ry2 = 0, rz2 = 0;
                    if (axis == "x") rx2 = sx2; else if (axis == "y") ry2 = sx2; else rz2 = sx2;
                    double aw2 = cx2;
                    double bx2 = model.PivotQX[pi2], by2 = model.PivotQY[pi2], bz2 = model.PivotQZ[pi2], bw2 = model.PivotQW[pi2];
                    double nx3 = aw2 * bx2 + rx2 * bw2 + ry2 * bz2 - rz2 * by2;
                    double ny3 = aw2 * by2 - rx2 * bz2 + ry2 * bw2 + rz2 * bx2;
                    double nz3 = aw2 * bz2 + rx2 * by2 - ry2 * bx2 + rz2 * bw2;
                    double nw3 = aw2 * bw2 - rx2 * bx2 - ry2 * by2 - rz2 * bz2;
                    double ln3 = Math.Sqrt(nx3 * nx3 + ny3 * ny3 + nz3 * nz3 + nw3 * nw3);
                    if (ln3 > 1e-9) { nx3 /= ln3; ny3 /= ln3; nz3 /= ln3; nw3 /= ln3; }
                    // rebuild the chain with this pivot's rotated bind orientation
                    int np2 = model.PivotParent.Length;
                    double[] q1x = (double[])model.PivotQX.Clone(), q1y = (double[])model.PivotQY.Clone();
                    double[] q1z = (double[])model.PivotQZ.Clone(), q1w = (double[])model.PivotQW.Clone();
                    q1x[pi2] = nx3; q1y[pi2] = ny3; q1z[pi2] = nz3; q1w[pi2] = nw3;
                    model.PosedWorld = ModelData.ChainWorld(model.PivotParent,
                        model.PivotPX, model.PivotPY, model.PivotPZ, q1x, q1y, q1z, q1w);
                }
            }
            // ---- pose: an ANIMATION frame replaces the bind pose for this render
            if (!string.IsNullOrEmpty(s.PoseName))
            {
                double[][] pose = null;
                if (model.AnimPose.TryGetValue(s.PoseName, out pose)) { model.PosedWorld = pose; }
                else { r.Notes += "pose-not-found:" + s.PoseName + " avail:" + string.Join(",", model.AnimNames.ToArray()) + " "; }
            }
            model.ComputeWorldVerts();
            if (s.SmoothShade != 0) model.ComputeVertexNormals();

            TexCache tc = new TexCache(s.TexDir);

            // ---- gather visible faces, compute bbox
            double minx = 1e9, maxx = -1e9, miny = 1e9, maxy = -1e9, minz = 1e9, maxz = -1e9;
            int meshesUsed = 0, meshesSkipped = 0;
            foreach (Mesh m in model.Meshes)
            {
                if (!m.Visible || !m.Textured || m.X == null || m.X.Length == 0 || m.A == null || m.A.Length == 0 || m.U == null || m.U.Length == 0)
                {
                    meshesSkipped++;
                    continue;
                }
                // skip additive FX quads (light beams, muzzle flashes) - they are not part of the cameo subject
                bool isFx = false;
                string mlow = (m.Name ?? "").ToLowerInvariant();
                if (mlow.Contains("fx") || mlow.Contains("muzzle") || mlow.Contains("beam") || mlow.Contains("flash")) isFx = true;
                if (m.TexNames != null && m.TexNames.Length > 0 && !isFx)
                {
                    isFx = true;
                    foreach (string tn in m.TexNames)
                    {
                        string low = tn.ToLowerInvariant();
                        if (!(low.Contains("beam") || low.Contains("flash") || low.Contains("glow") || low.Contains("fx"))) { isFx = false; break; }
                    }
                }
                if (isFx) { meshesSkipped++; m.Visible = false; continue; }
                if (m.WX == null) { meshesSkipped++; m.Visible = false; continue; }
                meshesUsed++;
                for (int i = 0; i < m.WX.Length; i++)
                {
                    if (m.WX[i] < minx) minx = m.WX[i]; if (m.WX[i] > maxx) maxx = m.WX[i];
                    if (m.WY[i] < miny) miny = m.WY[i]; if (m.WY[i] > maxy) maxy = m.WY[i];
                    if (m.WZ[i] < minz) minz = m.WZ[i]; if (m.WZ[i] > maxz) maxz = m.WZ[i];
                }
            }
            if (meshesUsed == 0)
            {
                r.Notes += "NO RENDERABLE MESHES";
                r.Px = new byte[W * H * 4];
                return r;
            }
            double cx = (minx + maxx) / 2, cy = (miny + maxy) / 2, cz = (minz + maxz) / 2;
            double dx0 = maxx - minx, dy0 = maxy - miny, dz0 = maxz - minz;
            double rad = 0.5 * Math.Sqrt(dx0 * dx0 + dy0 * dy0 + dz0 * dz0);   // half-diagonal of the bbox
            if (rad < 0.5) rad = 0.5;

            // ---- camera (always far enough that the whole bbox stays in front of the near plane)
            double azr = s.AzimuthDeg * Math.PI / 180.0;
            double elr = s.ElevationDeg * Math.PI / 180.0;
            double focal = s.FocalScale > 0.5 ? s.FocalScale : 3.2;
            double dist = focal * rad;
            double ex = cx + Math.Sin(azr) * Math.Cos(elr) * dist;
            double ey = cy + Math.Cos(azr) * Math.Cos(elr) * dist;
            double ez = cz + Math.Sin(elr) * dist;
            double fx = cx - ex, fy = cy - ey, fz = cz - ez;
            double fl = Math.Sqrt(fx * fx + fy * fy + fz * fz); fx /= fl; fy /= fl; fz /= fl;
            // right = normalize(cross(forward, up)) with up = (0,0,1)
            double rx = fy * 1.0 - fz * 0.0, ry = fz * 0.0 - fx * 1.0, rz = fx * 0.0 - fy * 0.0;
            double rl = Math.Sqrt(rx * rx + ry * ry + rz * rz); rx /= rl; ry /= rl; rz /= rl;
            // upv = cross(right, forward)
            double ux = ry * fz - rz * fy, uy = rz * fx - rx * fz, uz = rx * fy - ry * fx;

            // key light: upper-left, in FRONT of the subject (toward the camera side);
            // fill light: lower-right. Direction = TO the light from the surface.
            double kx = rx * (-0.45) + ux * 0.65 - fx * 0.60;
            double ky = ry * (-0.45) + uy * 0.65 - fy * 0.60;
            double kz = rz * (-0.45) + uz * 0.65 - fz * 0.60;
            double kl = Math.Sqrt(kx * kx + ky * ky + kz * kz); kx /= kl; ky /= kl; kz /= kl;
            double gx = rx * 0.50 + ux * (-0.25) - fx * 0.55;
            double gy = ry * 0.50 + uy * (-0.25) - fy * 0.55;
            double gz = rz * 0.50 + uz * (-0.25) - fz * 0.55;
            double gl = Math.Sqrt(gx * gx + gy * gy + gz * gz); gx /= gl; gy /= gl; gz /= gl;
            // rim light: from behind and above the subject, toward the camera - lights the far
            // edges of silhouettes (the retail-icon halo)
            double mx = -fx * 0.85 + ux * 0.5;
            double my = -fy * 0.85 + uy * 0.5;
            double mz = -fz * 0.85 + uz * 0.5;
            double ml = Math.Sqrt(mx * mx + my * my + mz * mz); mx /= ml; my /= ml; mz /= ml;

            // ---- project all vertices (per mesh), find projected bbox for fit
            // store per mesh: sx,sy arrays + camz
            List<double[]> allSx = new List<double[]>(), allSy = new List<double[]>(), allIz = new List<double[]>();
            List<Mesh> useMeshes = new List<Mesh>();
            double psxMin = 1e9, psxMax = -1e9, psyMin = 1e9, psyMax = -1e9;
            foreach (Mesh m in model.Meshes)
            {
                if (!m.Visible || !m.Textured || m.X == null || m.X.Length == 0 || m.A == null || m.A.Length == 0 || m.U == null || m.U.Length == 0) continue;
                int n = m.X.Length;
                double[] sx = new double[n], sy = new double[n], iz = new double[n];
                for (int i = 0; i < n; i++)
                {
                    double dx = m.WX[i] - ex, dy = m.WY[i] - ey, dz = m.WZ[i] - ez;
                    double cxp = dx * rx + dy * ry + dz * rz;
                    double cyp = dx * ux + dy * uy + dz * uz;
                    double czp = dx * fx + dy * fy + dz * fz;
                    if (czp < 0.01) czp = 0.01;
                    sx[i] = cxp / czp; sy[i] = cyp / czp; iz[i] = 1.0 / czp;
                    if (sx[i] < psxMin) psxMin = sx[i]; if (sx[i] > psxMax) psxMax = sx[i];
                    if (sy[i] < psyMin) psyMin = sy[i]; if (sy[i] > psyMax) psyMax = sy[i];
                }
                allSx.Add(sx); allSy.Add(sy); allIz.Add(iz);
                useMeshes.Add(m);
            }
            double sw = psxMax - psxMin, sh = psyMax - psyMin;
            if (sw < 1e-9) sw = 1e-9; if (sh < 1e-9) sh = 1e-9;
            double scale = Math.Min(s.FillRatio * W / sw, s.FillRatio * H / sh);
            double pcx = (psxMin + psxMax) / 2, pcy = (psyMin + psyMax) / 2;
            double originX = W / 2.0 - pcx * scale;
            double originY = H / 2.0 + pcy * scale + s.TargetBiasFrac * H; // +y is up in cam space -> subtract later

            // ---- background + zbuffer
            byte[] px = new byte[W * H * 4];
            float[] zbuf = new float[W * H];
            for (int i = 0; i < W * H; i++) zbuf[i] = float.MaxValue;

            // scene palettes: [skyTopR,G,B, skyHorR,G,B, gndHorR,G,B, gndBotR,G,B, noiseGnd, noiseSky]
            double[] pal;
            if (s.Scene == "cool") pal = new double[] { 62, 72, 92, 138, 150, 164, 96, 104, 110, 52, 58, 66, 20, 13 };
            else if (s.Scene == "olive") pal = new double[] { 68, 74, 68, 148, 146, 118, 108, 104, 76, 56, 54, 40, 26, 13 };
            else pal = new double[] { 50, 56, 72, 176, 142, 94, 148, 116, 78, 62, 50, 36, 28, 13 };  // dusk

            int horizonY = (int)(s.HorizonFrac * H);
            // ---- background ---------------------------------------------------------
            // BgTone 1 = NEUTRAL NON-REPEATING PLATE. The old noisy sky/horizon/scrub backdrop was
            // 36 icons of the same brown field, which is exactly the "grass tile" complaint. A soft
            // radial gradient plus a low-amplitude directional grain (seeded per subject) gives depth
            // without repeating: no horizon line, no scrub blotches, no two cells alike.
            // BgTone: 0 = legacy sky+ground, 1 = neutral gradient plate, 2 = dark plate
            bool neutral = s.BgTone >= 0.5;
            int bgMode = (s.BgTone >= 1.5) ? 2 : (neutral ? 1 : 0);
            double gb = s.GroundBlur;
            if (gb < 0) gb = 0; if (gb > 1) gb = 1;
            for (int y = 0; y < H; y++)
            {
                for (int x = 0; x < W; x++)
                {
                    double cr, cg, cb;
                    if (bgMode == 2)
                    {
                        // DARK PLATE (the project's own approved icon plate, StencilLib bg #14160f).
                        // This is the readability fix, and it is measurable: a dark subject on a
                        // mid-grey plate has almost no silhouette contrast (measured: HIMARS cell
                        // lum 61 on a plate lum 55 - invisible). A near-black plate guarantees
                        // every subject sits well above the background, which is what the retail
                        // icons and the approved stencil language both do.
                        double f = y / (double)Math.Max(1, H - 1);
                        cr = 18 + 12 * f; cg = 20 + 13 * f; cb = 25 + 15 * f;
                        double dxn = (x / (double)W - 0.5) * 2.0, dyn = (y / (double)H - 0.56) * 2.0;
                        double rr = Math.Sqrt(dxn * dxn + dyn * dyn);
                        double hot = Math.Max(0.0, 1.0 - rr / 1.15);
                        hot = hot * hot;
                        cr += 22 * hot; cg += 25 * hot; cb += 30 * hot;
                        double sd0 = s.SceneSeed;
                        double gr = VNoise(x * 0.026 + sd0 * 3.7, y * 0.038 + sd0 * 5.1) - 0.5;
                        double gr2 = (Hash2(x + (int)(sd0 * 17), y) % 32768 / 32767.0 - 0.5) * 2.6;
                        double amp0 = 7.0 * (1.0 - 0.6 * gb);
                        cr += gr * amp0 + gr2; cg += gr * amp0 + gr2; cb += gr * amp0 * 1.2 + gr2;
                    }
                    else if (neutral)
                    {
                        // vertical ramp: cool slate at the top, slightly warmer and lighter at the foot
                        double f = y / (double)Math.Max(1, H - 1);
                        double f2 = f * f;
                        cr = 46 + 34 * f2;
                        cg = 52 + 34 * f2;
                        cb = 62 + 26 * f2;
                        // soft radial hotspot behind the subject (uplight), centred slightly above middle
                        double dxn = (x / (double)W - 0.5) * 2.0, dyn = (y / (double)H - 0.58) * 2.0;
                        double rr = Math.Sqrt(dxn * dxn + dyn * dyn);
                        double hot = Math.Max(0.0, 1.0 - rr / 1.05);
                        hot = hot * hot;
                        cr += 26 * hot; cg += 30 * hot; cb += 34 * hot;
                        // very low-amplitude directional grain so the plate is not a plastic ramp
                        double sd0 = s.SceneSeed;
                        double gr = VNoise(x * 0.021 + sd0 * 3.7, y * 0.031 + sd0 * 5.1) - 0.5;
                        double gr2 = (Hash2(x + (int)(sd0 * 17), y) % 32768 / 32767.0 - 0.5) * 3.5;
                        double amp0 = 9.0 * (1.0 - 0.55 * gb);
                        cr += gr * amp0 + gr2; cg += gr * amp0 + gr2; cb += gr * amp0 * 1.15 + gr2;
                    }
                    else if (y < horizonY)
                    {
                        double f = y / (double)Math.Max(1, horizonY);
                        // sky: dark at top, brighter/warm haze toward the horizon; stretched cloud streaks
                        cr = pal[0] + (pal[3] - pal[0]) * f * f;
                        cg = pal[1] + (pal[4] - pal[1]) * f * f;
                        cb = pal[2] + (pal[5] - pal[2]) * f * f;
                    }
                    else
                    {
                        double f = (y - horizonY) / (double)Math.Max(1, H - horizonY);
                        cr = pal[6] + (pal[9] - pal[6]) * f;
                        cg = pal[7] + (pal[10] - pal[7]) * f;
                        cb = pal[8] + (pal[11] - pal[8]) * f;
                    }
                    if (!neutral)
                    {
                        // terrain texture: 3-octave value noise + per-pixel grain (retail-art detail)
                        double sd = s.SceneSeed;
                        double nLo = VNoise(x * 0.05 + sd * 7.31, y * 0.07 + sd * 3.17);
                        double nMid = VNoise(x * 0.17 + sd * 9.7, y * 0.23 + sd * 4.1);
                        double nHi = VNoise(x * 0.55 + sd * 11.7, y * 0.7 + sd * 5.3);
                        double amp = (y < horizonY) ? pal[13] : pal[12];
                        amp *= (1.0 - 0.7 * gb);
                        double grain = (Hash2(x + (int)(sd * 31), y) % 65536 / 65535.0 - 0.5) * 2.0 * amp * 0.85;
                        double dv = (nLo - 0.5) * 2.0 * amp + (nMid - 0.5) * 2.0 * amp * 0.9 + (nHi - 0.5) * 2.0 * amp * 0.5 + grain;
                        // scrub blotches: dark patches where the low octave dips (ground only)
                        double mul = 1.0;
                        if (y >= horizonY) {
                            if (nLo < 0.34) mul = 0.8;
                            else if (nLo < 0.44) mul = 0.92;
                            // sparse dark specks (rocks/shrubs)
                            double sp = VNoise(x * 1.7 + sd * 13.1, y * 1.9 + sd * 6.7);
                            if (sp > 0.93) mul *= 0.72;
                            else if (sp > 0.88) mul *= 0.86;
                        } else {
                            // cloud streaks: horizontally stretched, brighter where mid octave high
                            if (nMid > 0.62) { cr += 10; cg += 9; cb += 7; }
                        }
                        cr = (cr + dv) * mul; cg = (cg + dv) * mul; cb = (cb + dv) * mul;
                    }
                    if (cr < 0) cr = 0; if (cr > 255) cr = 255;
                    if (cg < 0) cg = 0; if (cg > 255) cg = 255;
                    if (cb < 0) cb = 0; if (cb > 255) cb = 255;
                    int o = (y * W + x) * 4;
                    px[o] = (byte)cr; px[o + 1] = (byte)cg; px[o + 2] = (byte)cb; px[o + 3] = 255;
                }
            }
            // horizon haze band (soft bright line where ground meets sky) - legacy backdrop only
            if (!neutral)
            for (int y = horizonY - 2; y <= horizonY + 1; y++)
            {
                if (y < 0 || y >= H) continue;
                double f = (y == horizonY || y == horizonY + 1) ? 0.35 : 0.18;
                for (int x = 0; x < W; x++)
                {
                    int o = (y * W + x) * 4;
                    px[o] = (byte)(px[o] + (200 - px[o]) * f);
                    px[o + 1] = (byte)(px[o + 1] + (180 - px[o + 1]) * f);
                    px[o + 2] = (byte)(px[o + 2] + (140 - px[o + 2]) * f);
                }
            }
            // vignette
            for (int y = 0; y < H; y++)
            {
                for (int x = 0; x < W; x++)
                {
                    double dxn = (x / (double)W - 0.5) * 2.0, dyn = (y / (double)H - 0.5) * 2.0;
                    double d = Math.Sqrt(dxn * dxn + dyn * dyn);
                    double v = 1.0 - 0.14 * Math.Max(0.0, d - 0.5) / 0.5;
                    if (v < 1.0)
                    {
                        int o = (y * W + x) * 4;
                        px[o] = (byte)(px[o] * v); px[o + 1] = (byte)(px[o + 1] * v); px[o + 2] = (byte)(px[o + 2] * v);
                    }
                }
            }
            // contact shadow ellipse under the model
            {
                double sbx = originX + 0 * scale; // subject centre in cam x
                // project the model's base centre (cx, cy, minz)
                double dx = cx - ex, dy = cy - ey, dz = (minz) - ez;
                double ccx = dx * rx + dy * ry + dz * rz, ccy = dx * ux + dy * uy + dz * uz, ccz = dx * fx + dy * fy + dz * fz;
                double shX = originX + ccx * scale;
                double shY = originY - ccy * scale;
                double shRx = rad * scale / Math.Max(0.1, ccz) * 0.55;
                double shRy = shRx * 0.30;
                int y0 = Math.Max(0, (int)(shY - shRy * 1.6)), y1 = Math.Min(H - 1, (int)(shY + shRy * 1.6));
                int x0 = Math.Max(0, (int)(shX - shRx * 1.6)), x1 = Math.Min(W - 1, (int)(shX + shRx * 1.6));
                for (int y = y0; y <= y1; y++)
                {
                    for (int x = x0; x <= x1; x++)
                    {
                        double nx = (x - shX) / shRx, ny = (y - shY) / shRy;
                        double d = nx * nx + ny * ny;
                        if (d > 1.0) continue;
                        double fall = 1.0 - d; fall = fall * fall;
                        double fac = 1.0 - s.ShadowStrength * fall;
                        int o = (y * W + x) * 4;
                        px[o] = (byte)(px[o] * fac); px[o + 1] = (byte)(px[o + 1] * fac); px[o + 2] = (byte)(px[o + 2] * fac);
                    }
                }
            }

            // ---- rasterize
            int[] samp = new int[4];
            double minL = 1e9, maxL = -1e9;
            int mi = 0;
            foreach (Mesh m in useMeshes)
            {
                double[] SX = allSx[mi], SY = allSy[mi], IZ = allIz[mi]; mi++;
                int nv = m.X.Length, nt = m.A.Length;
                Tex[] faceT = new Tex[nt];
                for (int i = 0; i < nt; i++)
                {
                    int tid = m.FaceTex != null && i < m.FaceTex.Length ? m.FaceTex[i] : 0;
                    if (tid < 0 || tid >= m.TexNames.Length) { faceT[i] = null; r.FacesSkipped++; continue; }
                    Tex t = tc.Get(m.TexNames[tid]);
                    faceT[i] = t;
                    if (t == null && !r.MissingList.Contains(m.TexNames[tid])) r.MissingList += m.TexNames[tid] + " ";
                }
                for (int i = 0; i < nt; i++)
                {
                    int a = m.A[i], bb = m.B[i], c = m.C[i];
                    if (a < 0 || a >= nv || bb < 0 || bb >= nv || c < 0 || c >= nv) { r.FacesSkipped++; continue; }
                    Tex t = faceT[i];
                    if (t == null) { r.FacesSkipped++; continue; }
                    r.Faces++;
                    double ax = originX + SX[a] * scale, ay = originY - SY[a] * scale;
                    double bx = originX + SX[bb] * scale, by = originY - SY[bb] * scale;
                    double ccx2 = originX + SX[c] * scale, ccy2 = originY - SY[c] * scale;
                    double za = IZ[a], zb = IZ[bb], zc = IZ[c];
                    // geometric normal (kept for the smooth-shading fallback and the debug modes)
                    double vax = m.WX[bb] - m.WX[a], vay = m.WY[bb] - m.WY[a], vaz = m.WZ[bb] - m.WZ[a];
                    double vbx = m.WX[c] - m.WX[a], vby = m.WY[c] - m.WY[a], vbz = m.WZ[c] - m.WZ[a];
                    double nx2 = vay * vbz - vaz * vby, ny2 = vaz * vbx - vax * vbz, nz2 = vax * vby - vay * vbx;
                    double nl = Math.Sqrt(nx2 * nx2 + ny2 * ny2 + nz2 * nz2);
                    if (nl < 1e-9) continue;
                    nx2 /= nl; ny2 /= nl; nz2 /= nl;
                    // face toward camera
                    double tcx = (m.WX[a] + m.WX[bb] + m.WX[c]) / 3 - ex;
                    double tcy = (m.WY[a] + m.WY[bb] + m.WY[c]) / 3 - ey;
                    double tcz = (m.WZ[a] + m.WZ[bb] + m.WZ[c]) / 3 - ez;
                    double view = tcx * nx2 + tcy * ny2 + tcz * nz2;
                    double faceFlip = 1.0;
                    if (view > 0) { nx2 = -nx2; ny2 = -ny2; nz2 = -nz2; faceFlip = -1.0; }
                    double shade, sha = 0, shb = 0, shc = 0;
                    double shadeGrain = 0;
                    if (s.SmoothShade != 0 && m.NX != null)
                    {
                        // per-vertex lighting: normals averaged over all faces that share the vertex
                        sha = ShadeAt(m.NX[a], m.NY[a], m.NZ[a], faceFlip, kx, ky, kz, gx, gy, gz, mx, my, mz, s);
                        shb = ShadeAt(m.NX[bb], m.NY[bb], m.NZ[bb], faceFlip, kx, ky, kz, gx, gy, gz, mx, my, mz, s);
                        shc = ShadeAt(m.NX[c], m.NY[c], m.NZ[c], faceFlip, kx, ky, kz, gx, gy, gz, mx, my, mz, s);
                        shade = (sha + shb + shc) / 3.0;
                    }
                    else
                    {
                        shade = ShadeAt(nx2, ny2, nz2, 1.0, kx, ky, kz, gx, gy, gz, mx, my, mz, s);
                        // micro-shading variation so large lit faces are not flat
                        shadeGrain = (Hash2((int)(nx2 * 997) + (int)(ny2 * 631), (int)(nz2 * 499)) % 512 / 511.0 - 0.5) * 0.06;
                    }

                    int x0 = (int)Math.Floor(Math.Min(ax, Math.Min(bx, ccx2)));
                    int x1 = (int)Math.Ceiling(Math.Max(ax, Math.Max(bx, ccx2)));
                    int y0 = (int)Math.Floor(Math.Min(ay, Math.Min(by, ccy2)));
                    int y1 = (int)Math.Ceiling(Math.Max(ay, Math.Max(by, ccy2)));
                    if (x0 < 0) x0 = 0; if (y0 < 0) y0 = 0;
                    if (x1 > W - 1) x1 = W - 1; if (y1 > H - 1) y1 = H - 1;
                    if (x0 > x1 || y0 > y1) continue;

                    double area = (bx - ax) * (ccy2 - ay) - (by - ay) * (ccx2 - ax);
                    if (Math.Abs(area) < 1e-12) continue;
                    double invA = 1.0 / area;
                    double uaz = m.U[a] * za, vaz2 = m.V[a] * za;
                    double ubz = m.U[bb] * zb, vbz2 = m.V[bb] * zb;
                    double ucz = m.U[c] * zc, vcz = m.V[c] * zc;
                    double tw = t.W, th = t.H;

                    for (int py = y0; py <= y1; py++)
                    {
                        for (int pxx = x0; pxx <= x1; pxx++)
                        {
                            double ppx = pxx + 0.5, ppy = py + 0.5;
                            double w0 = ((bx - ppx) * (ccy2 - ppy) - (by - ppy) * (ccx2 - ppx)) * invA;
                            double w1 = ((ccx2 - ppx) * (ay - ppy) - (ccy2 - ppy) * (ax - ppx)) * invA;
                            double w2 = 1.0 - w0 - w1;
                            if (w0 < -1e-4 || w1 < -1e-4 || w2 < -1e-4) continue;
                            double izp = w0 * za + w1 * zb + w2 * zc;
                            float zOld = zbuf[py * W + pxx];
                            if (izp > zOld * 1.0005) continue;
                            double up = (w0 * uaz + w1 * ubz + w2 * ucz) * izp;
                            double vp = (w0 * vaz2 + w1 * vbz2 + w2 * vcz) * izp;
                            if (s.FlipV != 0) vp = 1.0 - vp;
                            // wrap
                            up = up - Math.Floor(up);
                            vp = vp - Math.Floor(vp);
                            double fxp = up * tw - 0.5, fyp = vp * th - 0.5;
                            int ix = (int)Math.Floor(fxp), iy = (int)Math.Floor(fyp);
                            double frx = fxp - ix, fry = fyp - iy;
                            int x00 = ((ix % t.W) + t.W) % t.W, x10 = (((ix + 1) % t.W) + t.W) % t.W;
                            int y00 = ((iy % t.H) + t.H) % t.H, y10 = (((iy + 1) % t.H) + t.H) % t.H;
                            int o00 = (y00 * t.W + x00) * 4, o10 = (y00 * t.W + x10) * 4;
                            int o01 = (y10 * t.W + x00) * 4, o11 = (y10 * t.W + x10) * 4;
                            double w00 = (1 - frx) * (1 - fry), w10 = frx * (1 - fry), w01 = (1 - frx) * fry, w11 = frx * fry;
                            // Data is RGBA (see LoadTgaFile): +0=R, +1=G, +2=B
                            double tr = t.Data[o00 + 0] * w00 + t.Data[o10 + 0] * w10 + t.Data[o01 + 0] * w01 + t.Data[o11 + 0] * w11;
                            double tg = t.Data[o00 + 1] * w00 + t.Data[o10 + 1] * w10 + t.Data[o01 + 1] * w01 + t.Data[o11 + 1] * w11;
                            double tb = t.Data[o00 + 2] * w00 + t.Data[o10 + 2] * w10 + t.Data[o01 + 2] * w01 + t.Data[o11 + 2] * w11;
                            double ta = t.Data[o00 + 3] * w00 + t.Data[o10 + 3] * w10 + t.Data[o01 + 3] * w01 + t.Data[o11 + 3] * w11;
                            if (ta < 8) { /* NOTE: these TGAs carry converter alpha noise (scattered 0/255).
                                           The game treats model skins as opaque; we do the same. */ }
                            double tr2, tg2, tb2;
                            if (s.DebugMode == 2) { tr2 = Math.Min(255.0, Math.Abs(w0) * 255.0); tg2 = Math.Min(255.0, Math.Abs(w1) * 255.0); tb2 = Math.Min(255.0, Math.Abs(w2) * 255.0); } else if (s.DebugMode == 1)
                            {
                                tr2 = up * 255; tg2 = vp * 255; tb2 = 128;
                            }
                            else
                            {
                                tr2 = tr; tg2 = tg; tb2 = tb;
                            }
                            double shadeP = shade;
                            if (s.SmoothShade != 0) shadeP = w0 * sha + w1 * shb + w2 * shc + shadeGrain;
                            // UP-BIAS: separate the hull top from the sides. Without it a vehicle
                            // seen at low elevation is one value band, which is the "blob" the
                            // user rejected. World up is +Z in this space.
                            if (s.UpBias > 0.001)
                            {
                                double upn = w0 * (m.NZ != null ? m.NZ[a] : 0) + w1 * (m.NZ != null ? m.NZ[bb] : 0) + w2 * (m.NZ != null ? m.NZ[c] : 0);
                                if (upn < 0) upn = -upn;
                                shadeP *= (1.0 + s.UpBias * upn);
                            }
                            double outr, outg, outb;
                            if (s.ShadeBands > 0)
                            {
                                double tl = 0.299 * tr + 0.587 * tg + 0.114 * tb;
                                // The problem this solves, measured: the mod's donor textures are
                                // genuinely dark (ukr_y1himars mean lum 50, ukr_j1mig 80) but carry
                                // real surface detail (local gradient 32-45 per texture). A
                                // texture x lighting multiply therefore renders a single dark
                                // blob, and a global auto-level then normalises against the bright
                                // backdrop and flattens the subject.
                                // So: keep the texture's RELATIVE detail, but raise its mean to a
                                // fixed mid value so the lighting has room to form lit / mid /
                                // shadow bands above it. Detail is (tl/meanTone) which is
                                // scale-free, so brightening cannot wash it out.
                                //
                                // meanTone is derived per material from the texture, but a single
                                // constant is sufficient and deterministic: donor skins all sit
                                // in the 24-80 range, so 60 is a fair normaliser and the clamp
                                // keeps a genuinely bright texture from blowing out.
                                double rel = tl / 64.0;                 // texture detail, mean-1.0
                                if (rel < 0.25) rel = 0.25;
                                if (rel > 2.4) rel = 2.4;
                                double baseV = s.BaseVal;               // texture mean target in 0-255
                                double lit = baseV * rel;               // texture colour, mid value
                                double v = lit * shadeP;                // lighting multiplies
                                // N-band quantisation of the VALUE (optional): the retail-icon
                                // flat-plane read. bands=0 keeps continuous shading.
                                if (s.ShadeBands > 1)
                                {
                                    double nb = s.ShadeBands;
                                    int nbi = s.ShadeBands;
                                    double lo3 = 12.0, hi3 = 232.0;
                                    double tn3 = (v - lo3) / (hi3 - lo3);
                                    if (tn3 < 0) tn3 = 0; if (tn3 > 1) tn3 = 1;
                                    int bd = (int)Math.Floor(tn3 * nb);
                                    if (bd >= nbi) bd = nbi - 1;
                                    if (bd < 0) bd = 0;
                                    v = lo3 + (hi3 - lo3) * ((bd + 0.5) / nb);
                                }
                                // keep hue: scale the texture rgb so its luminance equals v
                                double tlm = Math.Max(1.0, tl);
                                outr = tr * (v / tlm);
                                outg = tg * (v / tlm);
                                outb = tb * (v / tlm);
                                // lift toward neutral so a dark olive skin does not read as olive mud
                                double lumO = 0.299 * outr + 0.587 * outg + 0.114 * outb;
                                double desat = s.DesatK;
                                if (desat < 0) desat = 0; if (desat > 1) desat = 1;
                                outr = outr + (lumO - outr) * desat;
                                outg = outg + (lumO - outg) * desat;
                                outb = outb + (lumO - outb) * desat;
                            }
                            else
                            {
                                outr = tr2 * shadeP; outg = tg2 * shadeP; outb = tb2 * shadeP;
                            }
                            // specular catch: the small bright patch that makes glass / polished
                            // steel read at icon size (cockpit, headlamp, bare metal)
                            if (s.SpecS > 0.001)
                            {
                                double sp2 = w0 * (m.NX != null ? m.NX[a] * kx + m.NY[a] * ky + m.NZ[a] * kz : 0)
                                           + w1 * (m.NX != null ? m.NX[bb] * kx + m.NY[bb] * ky + m.NZ[bb] * kz : 0)
                                           + w2 * (m.NX != null ? m.NX[c] * kx + m.NY[c] * ky + m.NZ[c] * kz : 0);
                                if (sp2 > 0)
                                {
                                    double spec = Math.Pow(sp2, s.SpecPow) * s.SpecS * 255.0;
                                    outr += spec; outg += spec; outb += spec * 0.95;
                                }
                            }
                            // highlight cap
                            if (outr > s.Cap) outr = s.Cap + (outr - s.Cap) * 0.12;
                            if (outg > s.Cap) outg = s.Cap + (outg - s.Cap) * 0.12;
                            if (outb > s.Cap) outb = s.Cap + (outb - s.Cap) * 0.12;
                            if (outr > 255) outr = 255; if (outg > 255) outg = 255; if (outb > 255) outb = 255;
                            int o = (py * W + pxx) * 4;                            px[o] = (byte)outr; px[o + 1] = (byte)outg; px[o + 2] = (byte)outb; px[o + 3] = 255;
                            zbuf[py * W + pxx] = (float)izp;
                            double lumv = 0.299 * outr + 0.587 * outg + 0.114 * outb;
                            if (lumv < minL) minL = lumv; if (lumv > maxL) maxL = lumv;
                        }
                    }
                }
            }

            r.TexturesMissing = tc.Missing.Count;
            foreach (string s2 in tc.Missing) r.MissingList += s2 + " ";
            r.MeshesUsed = meshesUsed; r.MeshesSkipped = meshesSkipped;
            r.MinLum = minL; r.MaxLum = maxL;

            // ---- exact silhouette mask (MaskOut=1): the zbuffer IS the subject coverage.
            // The stylizer needs this rather than a luminance threshold: the mod's donor
            // textures are genuinely dark (measured mean lum 44), so a threshold-based mask
            // swallows the subject and leaves the backdrop. Written as an alpha mask in R.
            if (s.MaskOut != 0)
            {
                int ncov = 0;
                for (int i = 0; i < W * H; i++)
                {
                    int o = i * 4;
                    bool cov = zbuf[i] < float.MaxValue * 0.25f;
                    if (cov) ncov++;
                    byte v = cov ? (byte)255 : (byte)0;
                    px[o] = v; px[o + 1] = v; px[o + 2] = v; px[o + 3] = 255;
                }
                r.Notes += " maskPixels=" + ncov;
                r.Px = px;
                return r;
            }

            // ---- sharpen (unsharp mask over the whole render) + silhouette outline
            if (s.Sharpen > 0.001)
            {
                byte[] src = (byte[])px.Clone();
                double k = s.Sharpen;
                for (int y = 1; y < H - 1; y++)
                {
                    for (int x = 1; x < W - 1; x++)
                    {
                        int o = (y * W + x) * 4;
                        for (int ch = 0; ch < 3; ch++)
                        {
                            double blur = (src[o - 4 + ch] + src[o + 4 + ch] + src[o - W * 4 + ch] + src[o + W * 4 + ch]) * 0.25;
                            double v = src[o + ch] + k * (src[o + ch] - blur);
                            if (v < 0) v = 0; if (v > 255) v = 255;
                            px[o + ch] = (byte)v;
                        }
                    }
                }
            }
            if (s.Outline != 0)
            {
                // object mask from the zbuffer
                bool[] mask = new bool[W * H];
                for (int i = 0; i < W * H; i++) { mask[i] = zbuf[i] < float.MaxValue * 0.25f; }
                bool[] dil = (bool[])mask.Clone();
                for (int y = 0; y < H; y++)
                {
                    for (int x = 0; x < W; x++)
                    {
                        if (mask[y * W + x]) continue;
                        // 3px dilation (reads as a 1.5px rim at 60x48)
                        bool near = false;
                        for (int dy = -3; dy <= 3 && !near; dy++)
                        {
                            for (int dx = -3; dx <= 3; dx++)
                            {
                                int nx = x + dx, ny = y + dy;
                                if (nx < 0 || ny < 0 || nx >= W || ny >= H) continue;
                                if (mask[ny * W + nx]) { near = true; break; }
                            }
                        }
                        if (near) dil[y * W + x] = true;
                    }
                }
                for (int i = 0; i < W * H; i++)
                {
                    if (dil[i] && !mask[i])
                    {
                        int o = i * 4;
                        px[o] = 14; px[o + 1] = 15; px[o + 2] = 20; px[o + 3] = 255;
                    }
                }
            }

            r.Px = px;
            r.Notes = ("meshes " + meshesUsed + " used / " + meshesSkipped + " skipped; faces " + r.Faces + " drawn / " + r.FacesSkipped + " skipped; " + r.Notes).Trim();
            return r;
        }
    }
}
