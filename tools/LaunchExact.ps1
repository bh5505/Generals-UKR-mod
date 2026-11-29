# LaunchExact.ps1 - launch Generals EXACTLY as the user does and classify with PID attribution.
#
# The user's repro is:  Generals.exe -mod <Mod>  (NO -noshellmap, NO -win, NO window flags).
# BootTest.ps1 always adds -noshellmap, so it CANNOT reproduce the user's symptom. This tool
# deliberately keeps the flag set minimal, and adds only the attribution machinery:
#   * clean process table before launch (we own the exe)
#   * crash file / dump must be attributable to OUR pid (mtime after launch + pid in dump name)
#   * a window is only accepted if GetWindowThreadProcessId == our pid AND class == 'Game Window'
#   * terminal verdict only: process exit, attributable crash, or 60 s survivor with real window
param(
  [Parameter(Mandatory=$true)][string]$Big,
  [string]$ModDir = 'UkraineMod',
  [int]$Reps = 1,
  [int]$TimeoutSec = 60,
  [string[]]$ExtraArgs = @(),
  [string]$Shot,
  [switch]$Vanilla,
  [string]$GameDir = 'C:\Program Files\EA Games\Command and Conquer Generals Zero Hour\Command and Conquer Generals Zero Hour'
)
$ErrorActionPreference = 'Stop'
$ud      = Join-Path ([Environment]::GetFolderPath('MyDocuments')) 'Command and Conquer Generals Zero Hour Data'
$crash   = Join-Path $ud 'ReleaseCrashInfo.txt'
$dumpDir = Join-Path $ud 'CrashDumps'
$modDirF = Join-Path $ud $ModDir
$exe     = Join-Path $GameDir 'Generals.exe'

Add-Type @"
using System;
using System.Text;
using System.Runtime.InteropServices;
public class UkrWin {
  [DllImport("user32.dll")] public static extern bool EnumWindows(EnumWindowsProc cb, IntPtr l);
  public delegate bool EnumWindowsProc(IntPtr h, IntPtr l);
  [DllImport("user32.dll", CharSet=CharSet.Unicode)] public static extern int GetClassName(IntPtr h, StringBuilder s, int n);
  [DllImport("user32.dll", CharSet=CharSet.Unicode)] public static extern int GetWindowText(IntPtr h, StringBuilder s, int n);
  [DllImport("user32.dll")] public static extern uint GetWindowThreadProcessId(IntPtr h, out uint pid);
  [DllImport("user32.dll")] public static extern bool IsWindowVisible(IntPtr h);
  [DllImport("user32.dll")] public static extern bool SetForegroundWindow(IntPtr h);
  [DllImport("user32.dll")] public static extern bool GetWindowRect(IntPtr h, out RECT r);
  [StructLayout(LayoutKind.Sequential)] public struct RECT { public int Left, Top, Right, Bottom; }
  public static IntPtr HandleForPid(uint want) {
    IntPtr found = IntPtr.Zero;
    EnumWindows(delegate(IntPtr h, IntPtr l) {
      uint pid; GetWindowThreadProcessId(h, out pid);
      if (pid != want) return true;
      var cn = new StringBuilder(256); GetClassName(h, cn, 256);
      if (cn.ToString().IndexOf("Game Window", StringComparison.OrdinalIgnoreCase) >= 0) {
        found = h; return false;
      }
      return true;
    }, IntPtr.Zero);
    return found;
  }
  public static string FindForPid(uint want) {
    string found = null;
    EnumWindows(delegate(IntPtr h, IntPtr l) {
      uint pid; GetWindowThreadProcessId(h, out pid);
      if (pid != want) return true;
      var cn = new StringBuilder(256); GetClassName(h, cn, 256);
      var tt = new StringBuilder(512); GetWindowText(h, tt, 512);
      if (cn.ToString().IndexOf("Game Window", StringComparison.OrdinalIgnoreCase) >= 0) {
        found = cn.ToString() + " | " + tt.ToString();
        return false;
      }
      return true;
    }, IntPtr.Zero);
    return found;
  }
}
"@

New-Item -ItemType Directory -Force $modDirF | Out-Null
if (-not $Vanilla) {
  Copy-Item $Big (Join-Path $modDirF "$ModDir.big") -Force
  Get-ChildItem $modDirF -File | Where-Object { $_.Name -ne "$ModDir.big" } | Remove-Item -Force -ErrorAction SilentlyContinue
}

$res = @()
for ($r = 1; $r -le $Reps; $r++) {
  Get-Process Generals -ErrorAction SilentlyContinue | ForEach-Object { try { $_.Kill(); $_.WaitForExit(8000) | Out-Null } catch {} }
  Start-Sleep -Seconds 3
  Remove-Item $crash -Force -ErrorAction SilentlyContinue
  if (Test-Path $dumpDir) { Remove-Item (Join-Path $dumpDir '*') -Force -ErrorAction SilentlyContinue }

  $launch = Get-Date
  $args = if ($Vanilla) { @() + $ExtraArgs } else { @('-mod', $ModDir) + $ExtraArgs }
  if ($args.Count -gt 0) {
    $p = Start-Process -FilePath $exe -ArgumentList $args -WorkingDirectory $GameDir -PassThru
  } else {
    $p = Start-Process -FilePath $exe -WorkingDirectory $GameDir -PassThru
  }
  $pid0 = $p.Id
  $verdict = $null; $why = ''; $win = $null

  while (((Get-Date) - $launch).TotalSeconds -lt $TimeoutSec) {
    if (-not $win) {
      $wv = [UkrWin]::FindForPid([uint32]$pid0)
      if ($wv) { $win = $wv }
    }
    if ($p.HasExited) {
      # Distinguish the three exit flavours. Only a crash FILE/DUMP proves our crash.
      $hasCrash = $false
      if (Test-Path $crash) { if ((Get-Item $crash).LastWriteTime -ge $launch) { $hasCrash = $true } }
      if (-not $hasCrash) {
        $dd = Get-ChildItem $dumpDir -Filter "*pid$pid0.dmp" -ErrorAction SilentlyContinue
        if ($dd) { $hasCrash = $true }
      }
      if ($p.ExitCode -eq 0) { $verdict = 'INCONCLUSIVE'; $why = 'clean exit 0' }
      elseif ($hasCrash) { $verdict = 'CRASHED'; $why = "exit=$($p.ExitCode)+crashfile" }
      else { $verdict = 'SELFEXIT'; $why = "exit=$($p.ExitCode), no crash artifact (shell-map artefact)" }
      break
    }
    if (Test-Path $crash) {
      $ci = Get-Item $crash
      if ($ci.LastWriteTime -ge $launch) { $verdict = 'CRASHED'; $why = 'crashfile'; break }
    }
    $d = Get-ChildItem $dumpDir -Filter "*pid$pid0.dmp" -ErrorAction SilentlyContinue
    if ($d -and $d[0].Length -gt 0) { $verdict = 'CRASHED'; $why = "dump($([int]($d[0].Length/1MB))MB)"; break }
    Start-Sleep -Milliseconds 300
  }
  if (-not $verdict) {
    # Harden: the window must be present AT THE END, not merely at some point during the run.
    $endWin = [UkrWin]::FindForPid([uint32]$pid0)
    if ($endWin -and $win) { $verdict = 'BOOTED'; $why = 'survived with Game Window still present at end' }
    elseif ($endWin) { $verdict = 'BOOTED'; $why = 'survived with Game Window present at end' }
    else { $verdict = 'INCONCLUSIVE'; $why = 'survived but no Game Window at end for our pid' }
    $win = $endWin
  }
  $secs = [int]((Get-Date) - $launch).TotalSeconds
  if ($Shot -and $verdict -eq 'BOOTED') {
    # Independent proof: capture the real window pixels before we kill it.
    try {
      Add-Type -AssemblyName System.Drawing
      $hw = [UkrWin]::HandleForPid([uint32]$pid0)
      if ($hw -ne [IntPtr]::Zero) {
        [void][UkrWin]::SetForegroundWindow($hw)
        Start-Sleep -Milliseconds 1200
        $rect = New-Object UkrWin+RECT
        [void][UkrWin]::GetWindowRect($hw, [ref]$rect)
        $wd = $rect.Right - $rect.Left; $ht = $rect.Bottom - $rect.Top
        if ($wd -gt 100 -and $ht -gt 100) {
          $bmp = New-Object System.Drawing.Bitmap $wd, $ht
          $g = [System.Drawing.Graphics]::FromImage($bmp)
          $g.CopyFromScreen($rect.Left, $rect.Top, 0, 0, (New-Object System.Drawing.Size $wd, $ht))
          $shotPath = "$Shot-run$r.png"
          $bmp.Save($shotPath, [System.Drawing.Imaging.ImageFormat]::Png)
          $g.Dispose(); $bmp.Dispose()
          "         screenshot: $shotPath (${wd}x${ht})"
        } else { "         screenshot skipped: window ${wd}x${ht}" }
      }
    } catch { "         screenshot failed: $($_.Exception.Message)" }
  }
  try { if (-not $p.HasExited) { $p.Kill() } } catch {}
  try { $p.WaitForExit(15000) | Out-Null } catch {}
  Start-Sleep -Seconds 2
  $res += [pscustomobject]@{ Run=$r; Verdict=$verdict; Why=$why; Secs=$secs; Window=$win }
  "  run ${r}: $verdict ($why) ${secs}s pid=$pid0"
  if ($win) { "         window: $win" }
  if ($verdict -eq 'CRASHED' -and (Test-Path $crash)) {
    Get-Content $crash | Where-Object { $_.Trim() } | Select-Object -First 3 | ForEach-Object { "         | $_" }
  }
}
$res | Group-Object Verdict | ForEach-Object { "$($_.Name)=$($_.Count)" }

