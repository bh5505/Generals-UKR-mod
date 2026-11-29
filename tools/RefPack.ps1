# RefPack.ps1 - EA RefPack decompressor (Add-Type C#), plus map load/save helpers. A-25.
# Spec: wiki.niotso.org/RefPack, cross-checked against OpenSAGE RefPackStream.cs.
# Container: "EAR\0" + Int32 LE uncompressed size + refpack stream (magic 0x10/0xFB variants).
$source = @'
using System;

public static class RefPack {
    // Returns the decompressed payload. Accepts with or without the "EAR\0"+size container.
    public static byte[] Decompress(byte[] input) {
        int pos = 0;
        if (input.Length >= 8 && input[0]=='E' && input[1]=='A' && input[2]=='R' && input[3]==0) {
            pos = 8; // skip container: 4 magic + 4 LE uncompressed size
        }
        if (pos >= input.Length) throw new InvalidOperationException("empty stream");
        int b1 = input[pos++];
        if ((b1 & 0x3E) != 0x10) throw new InvalidOperationException(string.Format("bad refpack magic 0x{0:X2}", b1));
        bool large = (b1 & 0x80) != 0;
        bool hasCompSize = (b1 & 0x01) != 0;
        int hdrId = input[pos++];
        if (hdrId != 0xFB) throw new InvalidOperationException(string.Format("bad refpack id 0x{0:X2}", hdrId));
        if (hasCompSize) pos += large ? 4 : 3;   // compressed size (not needed for decode)
        int sizeBytes = large ? 4 : 3;
        int outSize = 0;
        for (int i = 0; i < sizeBytes; i++) outSize = (outSize << 8) | input[pos++];
        byte[] outBuf = new byte[outSize];
        int op = 0;
        while (op < outSize) {
            if (pos >= input.Length) throw new InvalidOperationException("stream underrun");
            int cmd = input[pos++];
            if ((cmd & 0x80) == 0) {
                // 2-byte: 0DDLLLPP: [cmd][dist-low][lit 0-3][copy len 3-10, dist 1-1024]
                int bLow = input[pos++];
                int lit = cmd & 0x03;
                for (int i = 0; i < lit; i++) outBuf[op++] = input[pos++];
                int len = ((cmd & 0x1C) >> 2) + 3;
                int dist = (((cmd & 0x60) << 3) | bLow) + 1;
                for (int i = 0; i < len; i++) { outBuf[op] = outBuf[op - dist]; op++; }
            } else if ((cmd & 0x40) == 0) {
                // 3-byte: 10LLLLLL: [cmd][PPDDDDDD][DDDDDDDD][lit 0-3][copy len 4-67, dist 1-16384]
                int d0 = input[pos++]; int d1 = input[pos++];
                int lit = (d0 >> 6) & 0x03;
                for (int i = 0; i < lit; i++) outBuf[op++] = input[pos++];
                int len = (cmd & 0x3F) + 4;
                int dist = (((d0 & 0x3F) << 8) | d1) + 1;
                for (int i = 0; i < len; i++) { outBuf[op] = outBuf[op - dist]; op++; }
            } else if ((cmd & 0x20) == 0) {
                // 4-byte: 110DLLPP: [cmd][DDDDDDDD][DDDDDDDD][LLLLLLLL][lit 0-3][copy len 5-1028, dist 1-131072]
                int d0 = input[pos++]; int d1 = input[pos++]; int d2 = input[pos++];
                int lit = cmd & 0x03;
                for (int i = 0; i < lit; i++) outBuf[op++] = input[pos++];
                int len = ((cmd & 0x0C) << 6) + d2 + 5;
                int dist = (((cmd & 0x10) << 12) | (d0 << 8) | d1) + 1;
                for (int i = 0; i < len; i++) { outBuf[op] = outBuf[op - dist]; op++; }
            } else if (cmd < 0xFC) {
                // 1-byte literal run: 111PPPPP, (cmd&0x1F+1)*4 bytes
                int lit = ((cmd & 0x1F) + 1) << 2;
                for (int i = 0; i < lit; i++) outBuf[op++] = input[pos++];
            } else {
                // stop command: 111111PP, final literal 0-3
                int lit = cmd & 0x03;
                for (int i = 0; i < lit; i++) outBuf[op++] = input[pos++];
                break;
            }
        }
        if (op != outSize) throw new InvalidOperationException(string.Format("refpack size mismatch {0} != {1}", op, outSize));
        return outBuf;
    }

    public static bool IsCompressed(byte[] input) {
        return input != null && input.Length >= 8 && input[0]=='E' && input[1]=='A' && input[2]=='R' && input[3]==0;
    }
}
'@
if (-not ('RefPack' -as [type])) {
  Add-Type -TypeDefinition $source -Language CSharp
}

