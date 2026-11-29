# A12-Lifetime.ps1 - measure how long Generals survives and WHY it exited.
# Captures ExitCode, which distinguishes:
#    0 / -1  = the engine chose to exit (self-exit path, NOT a mod defect)
#   else    = abnormal termination
# Also polls window/focus so we can see whether loss of foreground precedes the exit.
param(
  [switch]$NoShellMap,
  [string]$Mod = 'UkraineMod',
  [int]$Seconds = 200,
  [int]$XRes = 800,
  [int]$YRes = 600
)
$ErrorActionPreference = 'Continue'
$w = 'C:\Users\libby\Default Project'
$gameDir = 'C:\Program Files\EA Games\Command and Conquer Generals Zero Hour\Command and Conquer Generals Zero Hour'
$exe = Join-Path $gameDir 'Generals.exe'

Add-Type @'
using System; using System.Runtime.InteropServices;
public class L12 {
  [DllImport("user32.dll")] public static extern IntPtr GetForegroundWindow();
  [DllImport("user32.dll")] public static extern bool SetForegroundWindow(IntPtr h);
  [DllImport("user32.dll")] public static extern bool BringWindowToTop(IntPtr h);
  [DllImport("user32.dll")] public static extern bool ShowWindow(IntPtr h,int c);
}
'@

Get-Process Generals -ErrorAction SilentlyContinue | Stop-Process -Force -ErrorAction SilentlyContinue
Start-Sleep -Seconds 3

$argv = @('-win', '-noaudio', '-novideo', '-nologo', '-xres', "$XRes", '-yres', "$YRes")
if ($NoShellMap) { $argv += '-noshellmap' }
if ($Mod) { $argv = @('-mod', $Mod) + $argv }
"args: $($argv -join ' ')"

$p = Start-Process -FilePath $exe -ArgumentList $argv -WorkingDirectory $gameDir -PassThru
$t0 = Get-Date
"pid=$($p.Id)"

$lastFg = $null
while (-not $p.HasExited -and ((Get-Date) - $t0).TotalSeconds -lt $Seconds) {
  Start-Sleep -Milliseconds 900
  try {
    $p.Refresh()
    if ($p.HasExited) { break }
    $h = $p.MainWindowHandle
    $fg = [L12]::GetForegroundWindow()
    $isFg = ($fg -eq $h -and $h -ne 0)
    if ($isFg -ne $lastFg) {
      "t={0,4:N1}s hwnd={1} foreground={2}" -f ((Get-Date) - $t0).TotalSeconds, $h, $isFg
      $lastFg = $isFg
    }
  } catch { }
}

$el = ((Get-Date) - $t0).TotalSeconds
if ($p.HasExited) {
  "EXITED after {0:N1}s  ExitCode={1}" -f $el, $p.ExitCode
} else {
  "STILL ALIVE after {0:N1}s - stopping it ourselves" -f $el
  $p.Kill(); $p.WaitForExit(5000) | Out-Null
}
$crash = 'C:\Users\libby\OneDrive\Documents\Command and Conquer Generals Zero Hour Data\ReleaseCrashInfo.txt'
"crashFile exists: $(Test-Path $crash)"
