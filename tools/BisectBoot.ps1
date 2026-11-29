# BisectBoot.ps1 - find which INI file makes the mod fail to boot.
#
# MECHANISM (verified in source):
#   `-mod <dir>` sets m_modDir and loads every *.big under it, recursively, in
#   case-insensitive lexicographic path order (BIGFileSystem.cpp:284-289,
#   FileSystem.h:66-75). A later archive SHADOWS an earlier one for the same path.
#   So: a-base.big (the real mod) + z-override.big (a tiny big containing an EMPTY
#   copy of one file) lets us disable exactly one INI without repacking 145 MB.
#
# USAGE
#   powershell -File tools\BisectBoot.ps1 -Empty 'Data\INI\Weapon\UkraineWeapon.ini'
#   powershell -File tools\BisectBoot.ps1 -Clear           # remove override, test baseline
param(
  [string]$GameDir = 'C:\Program Files\EA Games\Command and Conquer Generals Zero Hour\Command and Conquer Generals Zero Hour',
  [string[]]$Empty,
  [switch]$Clear,
  [int]$SettleSec = 25,
  [string]$BaseBig = 'C:\Users\libby\Default Project\mod\dist\UkraineMod.big'
)
$ErrorActionPreference = 'Stop'
# PowerShell trap: with -File, an array argument arrives comma-joined as ONE string.
$Empty = @($Empty | ForEach-Object { $_ -split ',' } | Where-Object { $_ -and $_.Trim() } | ForEach-Object { $_.Trim() })
$w = 'C:\Users\libby\Default Project'
$ud = Join-Path ([Environment]::GetFolderPath('MyDocuments')) 'Command and Conquer Generals Zero Hour Data'
$bis = Join-Path $ud 'Bisect'
$base = Join-Path $bis 'a-base.big'
$ovr  = Join-Path $bis 'z-override.big'

New-Item -ItemType Directory -Force $bis | Out-Null
if (-not (Test-Path $base)) {
  Copy-Item $BaseBig $base -Force
  "staged base: $base"
} else {
  $same = (Get-Item $base).Length -eq (Get-Item $BaseBig).Length
  if (-not $same) { Copy-Item $BaseBig $base -Force; 'refreshed base copy' }
}

# ---------- build override ----------
$tmp = Join-Path $env:TEMP ('bis-' + [guid]::NewGuid().ToString('N'))
if ($Empty -and $Empty.Count -gt 0) {
  foreach ($rel in $Empty) {
    $dst = Join-Path $tmp $rel
    New-Item -ItemType Directory -Force (Split-Path $dst -Parent) | Out-Null
    Set-Content -Path $dst -Value @('; emptied by BisectBoot.ps1 to test boot', '') -Encoding ASCII
  }
  & powershell -NoProfile -ExecutionPolicy Bypass -File (Join-Path $w 'tools\BigPack.ps1') -OutPath $ovr -OverlayDir $tmp | Out-Null
  "override: $($Empty -join ', ')"
} elseif ($Clear) {
  Remove-Item $ovr -Force -ErrorAction SilentlyContinue
  'override cleared (baseline test)'
}
if (Test-Path $tmp) { Remove-Item $tmp -Recurse -Force -ErrorAction SilentlyContinue }

# ---------- launch ----------
Get-Process Generals -ErrorAction SilentlyContinue | Stop-Process -Force -ErrorAction SilentlyContinue
Start-Sleep -Milliseconds 900
$crash = Join-Path $ud 'ReleaseCrashInfo.txt'
Remove-Item $crash -Force -ErrorAction SilentlyContinue
$p = Start-Process -FilePath (Join-Path $GameDir 'Generals.exe') -ArgumentList @('-win','-noaudio','-novideo','-nologo','-xres','800','-yres','600','-mod','Bisect') -WorkingDirectory $GameDir -PassThru
Start-Sleep -Seconds $SettleSec
# A crash shows either as a written ReleaseCrashInfo.txt or as the modal
# "Technical Difficulties..." dialog. The dialog KEEPS THE PROCESS ALIVE, so
# "process still running" is NOT evidence of a successful boot.
$crashed = Test-Path $crash
$dialog = $false
Add-Type @"
using System; using System.Text; using System.Runtime.InteropServices;
public class Bx {
  public delegate bool EP(IntPtr h, IntPtr l);
  [DllImport("user32.dll")] public static extern bool EnumWindows(EP cb, IntPtr l);
  [DllImport("user32.dll", CharSet=CharSet.Unicode)] public static extern int GetWindowTextW(IntPtr h, StringBuilder s, int n);
  [DllImport("user32.dll", CharSet=CharSet.Unicode)] public static extern int GetClassNameW(IntPtr h, StringBuilder s, int n);
  [DllImport("user32.dll")] public static extern bool IsWindowVisible(IntPtr h);
  [DllImport("user32.dll")] public static extern uint GetWindowThreadProcessId(IntPtr h, out uint pid);
  public static bool HasCrashDialog(uint want) {
    bool found = false;
    EnumWindows((h, l) => {
      uint pid; GetWindowThreadProcessId(h, out pid);
      if (pid != want || !IsWindowVisible(h)) return true;
      var c = new StringBuilder(256); GetClassNameW(h, c, 256);
      if (c.ToString() != "#32770") return true;
      var t = new StringBuilder(512); GetWindowTextW(h, t, 512);
      if (t.ToString().IndexOf("Technical", StringComparison.OrdinalIgnoreCase) >= 0) { found = true; return false; }
      return true;
    }, IntPtr.Zero);
    return found;
  }
}
"@
try { $dialog = [Bx]::HasCrashDialog([uint32]$p.Id) } catch { $dialog = $false }
# A real boot has the engine's own window class 'Game Window' with a Generals title.
Add-Type @"
using System; using System.Text; using System.Runtime.InteropServices;
public class Gw {
  public delegate bool EP(IntPtr h, IntPtr l);
  [DllImport("user32.dll")] public static extern bool EnumWindows(EP cb, IntPtr l);
  [DllImport("user32.dll", CharSet=CharSet.Unicode)] public static extern int GetWindowTextW(IntPtr h, StringBuilder s, int n);
  [DllImport("user32.dll", CharSet=CharSet.Unicode)] public static extern int GetClassNameW(IntPtr h, StringBuilder s, int n);
  [DllImport("user32.dll")] public static extern bool IsWindowVisible(IntPtr h);
  [DllImport("user32.dll")] public static extern uint GetWindowThreadProcessId(IntPtr h, out uint pid);
  public static string Find(uint want) {
    string r = null;
    EnumWindows((h, l) => {
      uint pid; GetWindowThreadProcessId(h, out pid);
      if (pid != want) return true;
      var c = new StringBuilder(256); GetClassNameW(h, c, 256);
      if (c.ToString() != "Game Window") return true;
      var t = new StringBuilder(512); GetWindowTextW(h, t, 512);
      r = c.ToString() + " | " + t.ToString();
      return false;
    }, IntPtr.Zero);
    return r;
  }
}
"@
$gameWin = $null
try { $gameWin = [Gw]::Find([uint32]$p.Id) } catch { $gameWin = $null }
"gameWindow=$gameWin"
$alive = -not $p.HasExited
"alive=$alive crashFile=$crashed crashDialog=$dialog"
if ($crashed) { (Get-Content $crash | Select-String 'Reason').Line.Trim() }
Get-Process Generals -ErrorAction SilentlyContinue | Stop-Process -Force -ErrorAction SilentlyContinue
if ($crashed -or $dialog) { 'RESULT: CRASHED' } elseif ($gameWin) { 'RESULT: BOOTED' } else { 'RESULT: INCONCLUSIVE (process gone, no crash file, no window)' }
