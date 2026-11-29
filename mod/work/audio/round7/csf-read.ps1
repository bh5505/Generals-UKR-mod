# csf-read.ps1 -- read specific labels out of a Generals .csf (C&C String File).
# Pure ASCII. Read-only.
#
# LAYOUT -- derived by walking the hex of the shipped file, NOT from the textbook
# CSF spec, because this file does not match it. Byte offsets below are absolute
# from the first LBL, which is at file offset 24 (a 0x20 prefix byte precedes it;
# every chunk in this file is preceded by that same 0x20).
#
#   'LBL' + u32 (=1) + u32 charLen + ASCII[charLen]     -> advance 11 + charLen
#   'STR' + u32 charLen + UTF16[charLen]                -> advance  7 + charLen*2
#   'RTS' + u32 charLen + UTF16[charLen]                -> advance  7 + charLen*2
#   'WRTS'/'ADD'/'WEND'/'END'                           -> no payload
#
# The label is ASCII. The VALUE is UTF-16LE. Mixing those up is exactly why a
# naive parser reports 0 labels and then "proves" a string is missing when it is
# present. charLen is in CHARACTERS, so UTF-16 payload width is charLen*2.
#
# SELF-CHECK: the parsed label count must equal the u32 at offset 8. If it does
# not, the parser is wrong and it says so instead of returning a confident no.
param([string]$Csf, [string[]]$Want)
$ErrorActionPreference = 'Stop'
$Want = @($Want | ForEach-Object { $_ -split ',' } | Where-Object { $_ -ne '' })

$cs = @'
using System;
using System.Collections.Generic;
using System.IO;
using System.Text;

public static class CsfReader
{
    public static Dictionary<string,string> Labels;
    public static int Parsed = 0;
    public static int HeaderCount = 0;

    public static void Parse(string path)
    {
        byte[] b = File.ReadAllBytes(path);
        Labels = new Dictionary<string, string>(StringComparer.OrdinalIgnoreCase);
        HeaderCount = BitConverter.ToInt32(b, 8);

        int i = 0;
        // find the first 'LBL'
        for (; i < b.Length - 3; i++)
            if (b[i] == (byte)'L' && b[i+1] == (byte)'B' && b[i+2] == (byte)'L') break;

        string cur = null;
        while (i < b.Length - 7)
        {
            // tags are 3 chars at i, length word at i+3
            if (b[i] == (byte)'L' && b[i+1] == (byte)'B' && b[i+2] == (byte)'L')
            {
                int cl = BitConverter.ToInt32(b, i + 7);
                int off = i + 11;
                if (cl < 0 || cl > 20000 || off + cl > b.Length) { i++; continue; }
                cur = Encoding.ASCII.GetString(b, off, cl);
                i = off + cl;
                continue;
            }
            if (b[i] == (byte)'S' && b[i+1] == (byte)'T' && b[i+2] == (byte)'R')
            {
                int cl = BitConverter.ToInt32(b, i + 3);
                int off = i + 7;
                if (cl < 0 || cl > 20000 || off + cl * 2 > b.Length) { i++; continue; }
                string v = cl > 0 ? Encoding.Unicode.GetString(b, off, cl * 2) : "";
                if (cur != null) { if (!Labels.ContainsKey(cur)) Labels[cur] = v; cur = null; }
                i = off + cl * 2;
                continue;
            }
            if (b[i] == (byte)'R' && b[i+1] == (byte)'T' && b[i+2] == (byte)'S')
            {
                int cl = BitConverter.ToInt32(b, i + 3);
                int off = i + 7;
                if (cl < 0 || cl > 20000 || off + cl * 2 > b.Length) { i++; continue; }
                i = off + cl * 2;
                continue;
            }
            i++;
        }
        Parsed = Labels.Count;
    }
}
'@

Add-Type -TypeDefinition $cs -Language CSharp

$path = (Resolve-Path $Csf).Path
[CsfReader]::Parse($path)
$sec = [CsfReader]::Labels

"file        : $path"
"header says : $([CsfReader]::HeaderCount) labels"
"parsed      : $([CsfReader]::Parsed) labels"
$ok = ([CsfReader]::Parsed -eq [CsfReader]::HeaderCount)
"SELF-CHECK  : " + $(if ($ok) { 'PASS (parsed count == header count)' } else { 'FAIL - parser is wrong, do not trust the lookups below' })
""
foreach ($w in $Want) {
  if ($sec.ContainsKey($w)) { "{0,-34} = {1}" -f $w, $sec[$w] }
  else { "{0,-34} = <NOT FOUND>" -f $w }
}
