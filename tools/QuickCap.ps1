# QuickCap.ps1 - launch and capture repeatedly using PrintWindow (immune to focus theft),
# from the moment a window appears. Reports the process lifetime so short matches are visible.
# Usage: QuickCap.ps1 -Tag q -EverySec 3 -TotalSec 45 [-Map ...]
param(
  [string]$Map = 'Maps\AllBuildingsAllSidesUnitTest_Save\AllBuildingsAllSidesUnitTest_Save.map',
  [string]$ModName = 'UkraineMod',
  [int]$EverySec = 3,
  [int]$TotalSec = 45,
  [string]$Tag = 'q',
  [switch]$NoMap
)
$ErrorActionPreference = 'Continue'
Add-Type -AssemblyName System.Drawing
Add-Type @'
using System;
using System.Runtime.InteropServices;
public class QC {
  [DllImport("user32.dll")] public static extern bool PrintWindow(IntPtr h, IntPtr hdc, uint f);
  [DllImport("user32.dll")] public static extern bool GetClientRect(IntPtr h, out R r);
  [DllImport("user32.dll")] public static extern bool SetForegroundWindow(IntPtr h);
  [DllImport("user32.dll")] public static extern bool ShowWindow(IntPtr h, int c);
  [DllImport("user32.dll")] public static extern bool MoveWindow(IntPtr h, int x, int y, int w, int hh, bool rp);
  [DllImport("user32.dll")] public static extern bool keybd_event(byte vk, byte sc, uint fl, IntPtr ex);
  [StructLayout(LayoutKind.Sequential)] public struct R { public int L,T,RR,B; }
}
'@
$g = 'C:\Program Files\EA Games\Command and Conquer Generals Zero Hour\Command and Conquer Generals Zero Hour'
$w = 'C:\Users\libby\Default Project'
$out = Join-Path $w ('mod\work\shots\' + $Tag)
New-Item -ItemType Directory -Force $out | Out-Null

Get-Process Generals -ErrorAction SilentlyContinue | Stop-Process -Force -ErrorAction SilentlyContinue
Start-Sleep -Seconds 3

$a = @('-quickstart', '-mod', $ModName, '-noaudio', '-novideo', '-noshellmap')
if (-not $NoMap) { $a += @('-map', $Map) }
'launching: ' + ($a -join ' ')
$proc = Start-Process -FilePath (Join-Path $g 'Generals.exe') -ArgumentList $a -WorkingDirectory $g -PassThru
"pid=$($proc.Id)"
$t0 = Get-Date
$i = 0
$parked = $false
while (((Get-Date) - $t0).TotalSeconds -lt $TotalSec) {
  $q = Get-Process Generals -ErrorAction SilentlyContinue | Where-Object { $_.MainWindowHandle -ne 0 } | Select-Object -First 1
  if (-not $q) { Start-Sleep -Milliseconds 800; continue }
  $h = $q.MainWindowHandle
  if (-not $parked) {
    [QC]::ShowWindow($h, 9) | Out-Null
    [QC]::MoveWindow($h, -8, -31, 835, 692, $true) | Out-Null
    Start-Sleep -Milliseconds 800
    $parked = $true
    'parked at t=' + [int]((Get-Date)-$t0).TotalSeconds + 's'
  }
  [QC]::SetForegroundWindow($h) | Out-Null
  $rc = New-Object QC+R
  [QC]::GetClientRect($h, [ref]$rc) | Out-Null
  $cw = $rc.RR; $ch = $rc.B
  if ($cw -gt 0 -and $ch -gt 0) {
    $bmp = New-Object System.Drawing.Bitmap($cw, $ch)
    $gfx = [System.Drawing.Graphics]::FromImage($bmp)
    $hdc = $gfx.GetHdc(); [QC]::PrintWindow($h, $hdc, 0) | Out-Null; $gfx.ReleaseHdc($hdc); $gfx.Dispose()
    $name = '{0}-{1:00}.png' -f $Tag, $i
    $bmp.Save((Join-Path $out $name), [System.Drawing.Imaging.ImageFormat]::Png)
    $bmp.Dispose()
    't={0}s {1}' -f [int]((Get-Date)-$t0).TotalSeconds, $name
    $i++
  }
  Start-Sleep -Seconds $EverySec
  if (-not (Get-Process Generals -ErrorAction SilentlyContinue)) {
    'PROCESS GONE at t=' + [int]((Get-Date)-$t0).TotalSeconds + 's'
    break
  }
}
Get-Process Generals -ErrorAction SilentlyContinue | Stop-Process -Force -ErrorAction SilentlyContinue
'done, frames=' + $i
