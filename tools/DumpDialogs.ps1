# DumpDialogs.ps1 - launch Generals with the mod and dump the text of any error dialog.
#
# WHY: the engine's release build shows a modal "Technical Difficulties" dialog whose body carries
# the real INI parse error (file + line). ReleaseCrashInfo.txt only says "Uncaught Exception during
# initialization". This reads the dialog's own child controls so we get the actual message.
param(
  [string]$GameDir = 'C:\Program Files\EA Games\Command and Conquer Generals Zero Hour\Command and Conquer Generals Zero Hour',
  [string]$ModArgs = '-mod UkraineMod',
  [int]$SettleSec = 25
)
$ErrorActionPreference = 'Stop'
Add-Type @"
using System;
using System.Text;
using System.Collections.Generic;
using System.Runtime.InteropServices;
public class Dlg {
  public delegate bool EnumProc(IntPtr h, IntPtr l);
  [DllImport("user32.dll")] public static extern bool EnumWindows(EnumProc cb, IntPtr l);
  [DllImport("user32.dll")] public static extern bool EnumChildWindows(IntPtr p, EnumProc cb, IntPtr l);
  [DllImport("user32.dll", CharSet=CharSet.Unicode)] public static extern int GetWindowTextW(IntPtr h, StringBuilder s, int n);
  [DllImport("user32.dll", CharSet=CharSet.Unicode)] public static extern int GetClassNameW(IntPtr h, StringBuilder s, int n);
  [DllImport("user32.dll")] public static extern bool IsWindowVisible(IntPtr h);
  [DllImport("user32.dll")] public static extern uint GetWindowThreadProcessId(IntPtr h, out uint pid);
  public static List<string> Dump() {
    var outp = new List<string>();
    EnumWindows((h, l) => {
      if (!IsWindowVisible(h)) return true;
      var cls = new StringBuilder(256); GetClassNameW(h, cls, 256);
      var txt = new StringBuilder(2048); GetWindowTextW(h, txt, 2048);
      uint pid; GetWindowThreadProcessId(h, out pid);
      string c = cls.ToString();
      if (c == "#32770" || txt.ToString().IndexOf("Technical", StringComparison.OrdinalIgnoreCase) >= 0) {
        outp.Add("DIALOG pid=" + pid + " class=" + c + " title=" + txt.ToString());
        EnumChildWindows(h, (ch, l2) => {
          var cc = new StringBuilder(256); GetClassNameW(ch, cc, 256);
          var ct = new StringBuilder(4096); GetWindowTextW(ch, ct, 4096);
          if (ct.Length > 0) outp.Add("   [" + cc.ToString() + "] " + ct.ToString());
          return true;
        }, IntPtr.Zero);
      }
      return true;
    }, IntPtr.Zero);
    return outp;
  }
}
"@
$exe = Join-Path $GameDir 'Generals.exe'
$crash = Join-Path ([Environment]::GetFolderPath('MyDocuments')) 'Command and Conquer Generals Zero Hour Data\ReleaseCrashInfo.txt'
if (Test-Path $crash) { Remove-Item $crash -Force -ErrorAction SilentlyContinue }
Get-Process Generals -ErrorAction SilentlyContinue | Stop-Process -Force -ErrorAction SilentlyContinue
Start-Sleep -Milliseconds 800
$p = Start-Process -FilePath $exe -ArgumentList $ModArgs -WorkingDirectory $GameDir -PassThru
"launched pid $($p.Id): $exe $ModArgs"
Start-Sleep -Seconds $SettleSec
$alive = -not $p.HasExited
"process alive after ${SettleSec}s: $alive"
$lines = [Dlg]::Dump()
if ($lines.Count -eq 0) { 'no error dialog found' } else { $lines | ForEach-Object { $_ } }
if (Test-Path $crash) { ''; '--- ReleaseCrashInfo.txt ---'; Get-Content $crash | ForEach-Object { $_ } }
if (-not $p.HasExited) { 'leaving process running' } else { "exit code: $($p.ExitCode)" }
