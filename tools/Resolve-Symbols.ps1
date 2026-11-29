# Resolve-Symbols.ps1 - resolve Generals.exe RVAs to function+line using the shipped generalszh.pdb
# via dbghelp P/Invoke (no SDK needed).
param([Parameter(Mandatory=$true)][string]$RvasCsv,
      [string]$ExePath = 'C:\Program Files\EA Games\Command and Conquer Generals Zero Hour\Command and Conquer Generals Zero Hour\generalszh.exe',
      [int]$Base = 0x400000)
$Rvas = $RvasCsv.Split(',') | ForEach-Object { [int64]($_.Trim()) }

Add-Type -TypeDefinition @'
using System;
using System.Runtime.InteropServices;
public class DbgHelp {
  [DllImport("dbghelp.dll", SetLastError=true)]
  public static extern bool SymSetOptions(uint opts);
  [DllImport("dbghelp.dll", SetLastError=true)]
  public static extern bool SymInitialize(IntPtr hProc, string searchPath, bool invade);
  [DllImport("dbghelp.dll", SetLastError=true, CharSet=CharSet.Unicode)]
  public static extern ulong SymLoadModuleEx(IntPtr hProc, IntPtr hFile, string imageName, string moduleName, ulong baseOfImage, uint imageSize, IntPtr data, uint flags);
  [StructLayout(LayoutKind.Sequential, CharSet=CharSet.Unicode)]
  public struct SYMBOL_INFOW {
    public ulong SizeOfStruct;
    public ulong TypeIndex;
    public ulong Reserved1;
    public ulong Reserved2;
    public uint Index;
    public uint Size;
    public ulong ModBase;
    public uint Flags;
    public ulong Value;
    public ulong Address;
    public uint Register;
    public uint Scope;
    public uint Tag;
    public uint NameLen;
    public uint MaxNameLen;
    [MarshalAs(UnmanagedType.ByValTStr, SizeConst=256)]
    public string Name;
  }
  [DllImport("dbghelp.dll", CharSet=CharSet.Unicode, SetLastError=true)]
  public static extern bool SymFromAddrW(IntPtr hProc, ulong address, out ulong displacement, ref SYMBOL_INFOW symbol);
  [StructLayout(LayoutKind.Sequential, CharSet=CharSet.Unicode)]
  public struct IMAGEHLP_LINEW64 {
    public uint SizeOfStruct;
    public uint Key;
    public uint LineNumber;
    public string FileName;
    public ulong Address;
  }
  [DllImport("dbghelp.dll", CharSet=CharSet.Unicode, SetLastError=true)]
  public static extern bool SymGetLineFromAddrW64(IntPtr hProc, ulong address, out uint displacement, ref IMAGEHLP_LINEW64 line);
}
'@

$opts = 0x00000010 -bor 0x00000004 -bor 0x00000002   # SYMOPT_LOAD_LINES(0x10) | UNDNAME(4)? actually LOAD_LINES=0x10, NO_PROMPTS=0x80000; use 0x10 | 0x80000
$null = [DbgHelp]::SymSetOptions(0x00000010 -bor 0x00080000)
$gameDir = Split-Path $ExePath
$hProc = [System.Diagnostics.Process]::GetCurrentProcess().Handle
if (-not [DbgHelp]::SymInitialize($hProc, $gameDir, $false)) { 'SymInitialize failed: ' + [Runtime.InteropServices.Marshal]::GetLastWin32Error(); exit 1 }
$baseLoaded = [DbgHelp]::SymLoadModuleEx($hProc, [IntPtr]::Zero, $ExePath, 'generalszh', [uint64]$Base, 0x650000, [IntPtr]::Zero, 0)
if ($baseLoaded -eq 0) { 'SymLoadModuleEx failed: ' + [Runtime.InteropServices.Marshal]::GetLastWin32Error(); exit 1 }
'module loaded at 0x{0:X}' -f $baseLoaded

foreach ($rva in $Rvas) {
  $addr = [uint64]($Base + $rva)
  $sym = New-Object 'DbgHelp+SYMBOL_INFOW'
  $sym.SizeOfStruct = [uint64]([System.Runtime.InteropServices.Marshal]::SizeOf([type]'DbgHelp+SYMBOL_INFOW') - 256)
  $sym.MaxNameLen = 256
  $disp = [uint64]0
  $name = '?'
  if ([DbgHelp]::SymFromAddrW($hProc, $addr, [ref]$disp, [ref]$sym)) { $name = $sym.Name }
  $line = New-Object 'DbgHelp+IMAGEHLP_LINEW64'
  $line.SizeOfStruct = [uint32]([System.Runtime.InteropServices.Marshal]::SizeOf([type]'DbgHelp+IMAGEHLP_LINEW64'))
  $ldisp = [uint32]0
  $src = ''
  if ([DbgHelp]::SymGetLineFromAddrW64($hProc, $addr, [ref]$ldisp, [ref]$line)) { $src = (Split-Path $line.FileName -Leaf) + ':' + $line.LineNumber }
  '   +0x{0:X}  {1} +0x{2:X}   {3}' -f $rva, $name, $disp, $src
}
