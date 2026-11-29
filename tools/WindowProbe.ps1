# WindowProbe.ps1 - launch Generals and enumerate its top-level windows.
# Distinguishes: running game vs modal crash MessageBox (#32770) vs dead process.
param(
  [string]$Tag='wp',
  [string]$ModName='UkraineMod',
  [int]$Seconds=40,
  [switch]$NoMod
)
$ErrorActionPreference='Continue'
$w='C:\Users\libby\Default Project'
$g='C:\Program Files\EA Games\Command and Conquer Generals Zero Hour\Command and Conquer Generals Zero Hour'
$ud='C:\Users\libby\OneDrive\Documents\Command and Conquer Generals Zero Hour Data'
Add-Type @'
using System;using System.Text;using System.Runtime.InteropServices;using System.Collections.Generic;
public class WP {
  public delegate bool EnumProc(IntPtr h, IntPtr l);
  [DllImport("user32.dll")] public static extern bool EnumWindows(EnumProc e, IntPtr l);
  [DllImport("user32.dll")] public static extern uint GetWindowThreadProcessId(IntPtr h, out uint pid);
  [DllImport("user32.dll")] public static extern int GetClassName(IntPtr h, StringBuilder s, int n);
  [DllImport("user32.dll")] public static extern int GetWindowText(IntPtr h, StringBuilder s, int n);
  [DllImport("user32.dll")] public static extern bool IsWindowVisible(IntPtr h);
  public static List<string> List(uint want){
    var res=new List<string>();
    EnumWindows((h,l)=>{
      uint pid; GetWindowThreadProcessId(h, out pid);
      if(pid==want){
        var c=new StringBuilder(256); GetClassName(h,c,256);
        var t=new StringBuilder(512); GetWindowText(h,t,512);
        res.Add(h.ToString("X")+" class='"+c+"' visible="+IsWindowVisible(h)+" title='"+t+"'");
      }
      return true;
    }, IntPtr.Zero);
    return res;
  }
}
'@
. (Join-Path $w 'tools\GameLock.ps1')
Clear-StaleGameLease|Out-Null
$lease=Wait-GameLease -TimeoutSec 900 -Label "WinProbe$Tag"
'lease'
$proc=$null
try{
  $a=@('-quickstart','-nologo','-noaudio','-novideo','-win','-noShellAnim')
  if(-not $NoMod){ $a += @('-mod',$ModName) }
  "args: $($a -join ' ')"
  $proc=Start-Process -FilePath (Join-Path $g 'Generals.exe') -ArgumentList $a -WorkingDirectory $g -PassThru
  "pid=$($proc.Id)"
  $t0=Get-Date
  while(((Get-Date)-$t0).TotalSeconds -lt $Seconds){
    Start-Sleep -Seconds 4
    $p=Get-Process -Id $proc.Id -ErrorAction SilentlyContinue
    if(-not $p){ "t=$([int]((Get-Date)-$t0).TotalSeconds)s PROCESS GONE"; break }
    "t=$([int]((Get-Date)-$t0).TotalSeconds)s alive=True"
    [WP]::List([uint32]$proc.Id) | ForEach-Object { "    $_" }
  }
} finally {
  if($proc){Get-Process Generals -ErrorAction SilentlyContinue|Where-Object{$_.Id -eq $proc.Id}|Stop-Process -Force -ErrorAction SilentlyContinue}
  Release-GameLease $lease
}
