// BootProbe.cs - deterministic boot classifier + first-chance exception witness.
//
// WHY THIS EXISTS
//   The old harness (BisectBoot.ps1) slept a fixed number of seconds and then
//   guessed. It is non-deterministic because (a) it cannot tell "still loading"
//   from "loaded", (b) leftover/competing Generals processes poison the user-data
//   dir, and (c) the modal crash dialog keeps the process alive, so "alive" means
//   nothing. This tool instead attaches as a real debugger and *watches the
//   process*, so the verdict is produced by an event, not by a timer.
//
//   Bonus: because it is a debugger, it sees every C++ `throw`. MSVC compiles all
//   `throw x` into `_CxxThrowException` -> exception code 0xE06D7363 with
//   ExceptionInformation[2] = &thrownObject. We print the thrown value, the
//   symbol of the throw site and a full stack, so an INI error names itself
//   instead of being swallowed by GameEngine.cpp's `catch (ErrorCode)`.
//
// VERDICT RULES (event driven)
//   BOOTED   : a visible window of class "Game Window" appears for the process
//   CRASHED  : ReleaseCrashInfo.txt is (re)written, or a #32770 "Technical
//              Difficulties" dialog appears, or the process exits non-zero
//   INCONCLUSIVE: process exited 0 without ever showing a window
//
// USAGE
//   BootProbe.exe -mod <name> [-settle 90] [-extra "-xres 800 -yres 600"]
//                 [-trace] [-watch 0]
//   -watch 0  disables first-chance tracing (faster, quieter)

using System;
using System.Collections.Generic;
using System.Diagnostics;
using System.IO;
using System.Runtime.InteropServices;
using System.Text;
using System.Threading;

static class BootProbe
{
    // ---------------- Win32 ----------------
    [DllImport("kernel32.dll", SetLastError = true, CharSet = CharSet.Unicode)]
    static extern bool CreateProcessW(string app, string cmd, IntPtr pa, IntPtr ta,
        bool inherit, uint flags, IntPtr env, string cwd, ref STARTUPINFO si, out PROCESS_INFORMATION pi);

    [DllImport("kernel32.dll", SetLastError = true)]
    static extern bool WaitForDebugEvent(out DEBUG_EVENT e, uint ms);

    [DllImport("kernel32.dll", SetLastError = true)]
    static extern bool ContinueDebugEvent(uint pid, uint tid, uint status);

    [DllImport("kernel32.dll", SetLastError = true)]
    static extern bool DebugActiveProcessStop(uint pid);

    [DllImport("kernel32.dll")]
    static extern bool TerminateProcess(IntPtr h, uint code);

    [DllImport("kernel32.dll")]
    static extern bool CloseHandle(IntPtr h);

    [DllImport("kernel32.dll", SetLastError = true)]
    static extern IntPtr OpenThread(uint access, bool inherit, uint tid);

    [DllImport("kernel32.dll", SetLastError = true)]
    static extern bool GetThreadContext(IntPtr h, IntPtr ctx);

    [DllImport("kernel32.dll", SetLastError = true)]
    static extern bool ReadProcessMemory(IntPtr h, IntPtr addr, byte[] buf, IntPtr size, out IntPtr read);

    [DllImport("kernel32.dll", SetLastError = true)]
    static extern bool ReadProcessMemory(IntPtr h, IntPtr addr, IntPtr buf, IntPtr size, out IntPtr read);

    [DllImport("kernel32.dll")]
    static extern uint GetProcessId(IntPtr h);

    // dbghelp
    [DllImport("dbghelp.dll", SetLastError = true)]
    static extern bool SymInitialize(IntPtr h, string path, bool invade);
    [DllImport("dbghelp.dll")]
    static extern uint SymSetOptions(uint o);
    [DllImport("dbghelp.dll", SetLastError = true)]
    static extern ulong SymLoadModuleEx(IntPtr h, IntPtr f, string img, string mod, ulong baseAddr,
        uint size, IntPtr data, uint flags);
    [DllImport("dbghelp.dll", SetLastError = true, CharSet = CharSet.Ansi)]
    static extern bool SymFromAddr(IntPtr h, ulong addr, out ulong disp, IntPtr symInfo);
    [DllImport("dbghelp.dll", SetLastError = true, CharSet = CharSet.Ansi)]
    static extern bool SymGetLineFromAddr64(IntPtr h, ulong addr, out uint disp, IntPtr line);
    [DllImport("dbghelp.dll")]
    static extern bool SymSetSearchPath(IntPtr h, string path);
    [DllImport("dbghelp.dll")]
    static extern bool SymGetSearchPath(IntPtr h, StringBuilder buf, int len);

    [StructLayout(LayoutKind.Sequential, CharSet = CharSet.Unicode)]
    struct STARTUPINFO
    {
        public int cb; public string lpReserved; public string lpDesktop; public string lpTitle;
        public int dwX, dwY, dwXSize, dwYSize, dwXCountChars, dwYCountChars, dwFillAttribute;
        public int dwFlags; public short wShowWindow, cbReserved2;
        public IntPtr lpReserved2, hStdInput, hStdOutput, hStdError;
    }
    [StructLayout(LayoutKind.Sequential)]
    struct PROCESS_INFORMATION { public IntPtr hProcess, hThread; public uint dwProcessId, dwThreadId; }

    [StructLayout(LayoutKind.Sequential)]
    struct CREATE_PROCESS_DEBUG_INFO
    {
        public IntPtr hFile, hProcess, hThread, lpBaseOfImage;
        public uint dwDebugInfoFileOffset, nDebugInfoSize, lpThreadLocalBase, lpStartAddress, lpImageName;
        public short fUnicode;
    }
    [StructLayout(LayoutKind.Sequential)]
    struct LOAD_DLL_DEBUG_INFO
    {
        public IntPtr hFile, lpBaseOfDll; public uint dwDebugInfoFileOffset, nDebugInfoSize; public IntPtr lpImageName; public short fUnicode;
    }
    [StructLayout(LayoutKind.Sequential)]
    struct EXIT_PROCESS_DEBUG_INFO { public uint dwExitCode; }
    [StructLayout(LayoutKind.Sequential)]
    struct CREATE_THREAD_DEBUG_INFO { public IntPtr hThread, lpThreadLocalBase, lpStartAddress; }
    [StructLayout(LayoutKind.Sequential)]
    struct EXIT_THREAD_DEBUG_INFO { public uint dwExitCode; }
    [StructLayout(LayoutKind.Sequential)]
    struct OUTPUT_DEBUG_STRING_INFO { public IntPtr lpDebugStringData; public short fUnicode; public short nDebugStringLength; }
    [StructLayout(LayoutKind.Sequential)]
    struct RIP_INFO { public uint dwError, dwType; }

    // Fully blittable: the fixed 15-entry EXCEPTION_INFORMATION array is spelled out
    // as individual fields because a managed array inside an explicit-layout union
    // is not allowed to overlap the other union members.
    [StructLayout(LayoutKind.Sequential)]
    struct EXCEPTION_RECORD
    {
        public uint ExceptionCode, ExceptionFlags;
        public IntPtr ExceptionRecord, ExceptionAddress;
        public uint NumberParameters;
        public UIntPtr EI0, EI1, EI2, EI3, EI4, EI5, EI6, EI7,
                       EI8, EI9, EI10, EI11, EI12, EI13, EI14;

        public ulong Info(int i)
        {
            switch (i)
            {
                case 0: return EI0.ToUInt64();
                case 1: return EI1.ToUInt64();
                case 2: return EI2.ToUInt64();
                case 3: return EI3.ToUInt64();
                default: return 0;
            }
        }
    }
    [StructLayout(LayoutKind.Sequential)]
    struct EXCEPTION_DEBUG_INFO { public EXCEPTION_RECORD ExceptionRecord; public uint dwFirstChance; }

    [StructLayout(LayoutKind.Explicit)]
    struct DEBUG_EVENT_UNION
    {
        [FieldOffset(0)] public EXCEPTION_DEBUG_INFO Exception;
        [FieldOffset(0)] public CREATE_PROCESS_DEBUG_INFO CreateProcessInfo;
        [FieldOffset(0)] public LOAD_DLL_DEBUG_INFO LoadDll;
        [FieldOffset(0)] public EXIT_PROCESS_DEBUG_INFO ExitProcess;
        [FieldOffset(0)] public CREATE_THREAD_DEBUG_INFO CreateThread;
        [FieldOffset(0)] public EXIT_THREAD_DEBUG_INFO ExitThread;
        [FieldOffset(0)] public OUTPUT_DEBUG_STRING_INFO DebugString;
        [FieldOffset(0)] public RIP_INFO RipInfo;
    }
    [StructLayout(LayoutKind.Sequential)]
    struct DEBUG_EVENT { public uint dwDebugEventCode, dwProcessId, dwThreadId; public DEBUG_EVENT_UNION u; }

    // x86 CONTEXT (716 bytes) - only Eip/Ebp/Esp are used
    [StructLayout(LayoutKind.Explicit, Size = 716)]
    struct CONTEXT_X86
    {
        [FieldOffset(0)] public uint ContextFlags;
        [FieldOffset(180)] public uint Ebp;
        [FieldOffset(184)] public uint Eip;
        [FieldOffset(196)] public uint Esp;
    }

    [StructLayout(LayoutKind.Sequential)]
    struct SYMBOL_INFO_HDR
    {
        public uint SizeOfStruct, TypeIndex, Reserved0, Reserved1, Reserved2, Reserved3, Reserved4, Reserved5;
        public uint Index, Size, ModBase, Flags;
        public ulong Reserved6, Reserved7;
        public uint NameLen, MaxNameLen;
    }
    [StructLayout(LayoutKind.Sequential)]
    struct IMAGEHLP_LINE64
    {
        public uint SizeOfStruct; public IntPtr Key; public uint LineNumber; public IntPtr FileName; public ulong Address;
    }

    // window enum
    delegate bool EnumProc(IntPtr h, IntPtr l);
    [DllImport("user32.dll")] static extern bool EnumWindows(EnumProc cb, IntPtr l);
    [DllImport("user32.dll", CharSet = CharSet.Unicode)] static extern int GetWindowTextW(IntPtr h, StringBuilder s, int n);
    [DllImport("user32.dll", CharSet = CharSet.Unicode)] static extern int GetClassNameW(IntPtr h, StringBuilder s, int n);
    [DllImport("user32.dll")] static extern bool IsWindowVisible(IntPtr h);
    [DllImport("user32.dll")] static extern uint GetWindowThreadProcessId(IntPtr h, out uint pid);

    const uint DEBUG_ONLY_THIS_PROCESS = 0x00000002;
    const uint DBG_CONTINUE = 0x00010002;
    const uint DBG_EXCEPTION_NOT_HANDLED = 0x80010001;
    const uint EXCEPTION_BREAKPOINT = 0x80000003;
    const uint EXCEPTION_SINGLE_STEP = 0x80000004;
    const uint EXCEPTION_CXX = 0xE06D7363;
    const uint CONTEXT_FULL = 0x00010007;

    static IntPtr hProc = IntPtr.Zero;
    static ulong imgBase = 0;
    static string imgPath = "";
    static bool symReady = false;
    static bool trace = false;
    static readonly List<string> traceLog = new List<string>();
    static int traceCount = 0;

    // ---------------- symbol helper ----------------
    static readonly Dictionary<ulong, string> symCache = new Dictionary<ulong, string>();

    static string Sym(ulong addr)
    {
        if (!symReady || addr == 0) return null;
        string s;
        if (symCache.TryGetValue(addr, out s)) return s;
        s = null;
        // SYMBOL_INFO + name buffer
        int bufSize = Marshal.SizeOf(typeof(SYMBOL_INFO_HDR)) + 512;
        IntPtr buf = Marshal.AllocHGlobal(bufSize);
        try
        {
            for (int i = 0; i < bufSize; i++) Marshal.WriteByte(buf, i, 0);
            Marshal.WriteInt32(buf, 0, Marshal.SizeOf(typeof(SYMBOL_INFO_HDR)));
            Marshal.WriteInt32(buf, 76, 512); // MaxNameLen offset
            ulong disp;
            if (SymFromAddr(hProc, addr, out disp, buf))
            {
                int nameLen = Marshal.ReadInt32(buf, 72); // NameLen
                string name = Marshal.PtrToStringAnsi(new IntPtr(buf.ToInt64() + Marshal.SizeOf(typeof(SYMBOL_INFO_HDR))), nameLen);
                s = name;
                IntPtr lb = Marshal.AllocHGlobal(Marshal.SizeOf(typeof(IMAGEHLP_LINE64)));
                try
                {
                    for (int i = 0; i < Marshal.SizeOf(typeof(IMAGEHLP_LINE64)); i++) Marshal.WriteByte(lb, i, 0);
                    Marshal.WriteInt32(lb, 0, Marshal.SizeOf(typeof(IMAGEHLP_LINE64)));
                    uint ldisp;
                    if (SymGetLineFromAddr64(hProc, addr, out ldisp, lb))
                    {
                        IntPtr fn = Marshal.ReadIntPtr(lb, 12); // FileName offset
                        uint ln = (uint)Marshal.ReadInt32(lb, 8);
                        s += "  (" + Path.GetFileName(Marshal.PtrToStringAnsi(fn)) + ":" + ln + ")";
                    }
                }
                finally { Marshal.FreeHGlobal(lb); }
            }
        }
        finally { Marshal.FreeHGlobal(buf); }
        symCache[addr] = s;
        return s;
    }

    static string Hex(ulong v) { return "0x" + v.ToString("X8"); }
    static string Hex(long v) { return Hex(unchecked((ulong)v)); }
    static string Sym(long addr) { return Sym(unchecked((ulong)addr)); }

    static byte[] ReadMem(IntPtr addr, int len)
    {
        byte[] b = new byte[len];
        IntPtr got;
        if (!ReadProcessMemory(hProc, addr, b, (IntPtr)len, out got)) return null;
        return b;
    }

    static uint ReadDword(IntPtr addr)
    {
        byte[] b = ReadMem(addr, 4);
        if (b == null) return 0;
        return BitConverter.ToUInt32(b, 0);
    }

    static string ReadAnsi(IntPtr addr, int max)
    {
        byte[] b = ReadMem(addr, max);
        if (b == null) return null;
        int n = Array.IndexOf(b, (byte)0);
        if (n < 0) n = max;
        // printable check
        for (int i = 0; i < n; i++) if (b[i] < 9 || (b[i] > 13 && b[i] < 32) || b[i] > 126) return null;
        return Encoding.ASCII.GetString(b, 0, n);
    }

    // ---------------- stack scan ----------------
    // Walk the EBP chain when it is sane, then fall back to a raw stack scan for
    // dwords that land inside the main image. Good enough to identify a throw
    // site; we are not debugging, we are locating.
    static List<ulong> StackAddrs(CONTEXT_X86 ctx)
    {
        var list = new List<ulong>();
        var seen = new HashSet<ulong>();
        uint ebp = ctx.Ebp;
        for (int i = 0; i < 64 && ebp > 0x1000 && ebp < 0x7FFFFFF0; i++)
        {
            byte[] fr = ReadMem((IntPtr)ebp, 8);
            if (fr == null) break;
            uint next = BitConverter.ToUInt32(fr, 0);
            uint ret = BitConverter.ToUInt32(fr, 4);
            if (ret == 0) break;
            if (seen.Contains(ret)) break;
            seen.Add(ret);
            list.Add(ret);
            if (next <= ebp) break;
            ebp = next;
        }
        if (list.Count > 2) return list;
        // fallback: scan the stack
        list.Clear(); seen.Clear();
        uint esp = ctx.Esp;
        byte[] st = ReadMem((IntPtr)esp, 2048);
        if (st != null)
        {
            for (int i = 0; i + 4 <= st.Length; i += 4)
            {
                uint v = BitConverter.ToUInt32(st, i);
                if (v >= imgBase && v < imgBase + 0x00A00000 && !seen.Contains(v))
                {
                    seen.Add(v); list.Add(v);
                    if (list.Count >= 24) break;
                }
            }
        }
        return list;
    }

    // Resolve the C++ exception's *type* via MSVC ThrowInfo RTTI. This is what tells us
    // whether the thrown object is an ErrorCode, an INIException, or something else
    // entirely (the latter is the only thing GameEngine.cpp's catch(ErrorCode) misses).
    // _CxxThrowException ABI: EI[0]=0x19930520 EH magic, EI[1]=&ThrowInfo, EI[2]=&object.
    static string ThrowTypeName(ulong throwInfo)
    {
        if (throwInfo == 0) return null;
        try
        {
            // struct ThrowInfo { uint32 attributes, pmfnUnwind, pForwardCompat, pCatchableTypeArray; }
            uint cta = ReadDword((IntPtr)(throwInfo + 12));
            if (cta == 0) return null;
            // struct CatchableTypeArray { int32 nCatchableTypes; uint32 arrayOfCatchableTypes[n]; }
            int n = (int)ReadDword((IntPtr)cta);
            if (n <= 0 || n > 64) return null;
            uint ct = ReadDword((IntPtr)(cta + 4));
            if (ct == 0) return null;
            // struct CatchableType { uint32 properties; uint32 pType; ... }
            uint td = ReadDword((IntPtr)(ct + 4));
            if (td == 0) return null;
            // struct TypeDescriptor { void* pVFTable; void* spare; char name[]; }
            string mangled = ReadAnsi((IntPtr)(td + 8), 256);
            return Demangle(mangled);
        }
        catch { return null; }
    }

    // MSVC type names look like ".?AVINIException@@" / ".?AV?$vector@...".
    static string Demangle(string m)
    {
        if (string.IsNullOrEmpty(m)) return m;
        if (!m.StartsWith(".?A")) return m;
        string s = m.Substring(3);
        bool isPtr = s.StartsWith("P");
        if (isPtr) s = s.Substring(1);
        if (s.StartsWith("V") || s.StartsWith("U")) s = s.Substring(1);
        // strip trailing "@@"
        while (s.EndsWith("@")) s = s.Substring(0, s.Length - 1);
        if (s.StartsWith("?$"))
        {
            // templated name; return as-is for readability
            return s + (isPtr ? "*" : "");
        }
        return s.Replace("@", "::") + (isPtr ? "*" : "");
    }

    static string DescribeCxxThrow(EXCEPTION_RECORD er, CONTEXT_X86 ctx, ulong objPtr)
    {
        var sb = new StringBuilder();
        sb.Append("    throw at ").Append(Hex(er.ExceptionAddress.ToInt64()));
        string th = Sym(er.ExceptionAddress.ToInt64());
        if (th != null) sb.Append("  ").Append(th);
        sb.AppendLine();

        ulong throwInfo = er.Info(1);
        string typeName = ThrowTypeName(throwInfo);
        sb.Append("    C++ type: ").AppendLine(typeName ?? "(unknown)");

        if (objPtr != 0)
        {
            uint w0 = ReadDword((IntPtr)objPtr);
            if (w0 >= 0xdead0001 && w0 <= 0xdead0100)
            {
                string[] names = { "ERROR_BUG", "ERROR_OUT_OF_MEMORY", "ERROR_BAD_ARG",
                    "ERROR_INVALID_FILE_VERSION", "ERROR_CORRUPT_FILE_FORMAT", "ERROR_BAD_INI",
                    "ERROR_INVALID_D3D" };
                uint idx = w0 - 0xdead0001;
                sb.Append("    thrown ErrorCode ").Append(Hex(w0))
                  .Append(" (").Append(idx < names.Length ? names[idx] : "?").AppendLine(")");
            }
            else
            {
                // INIException is { char* mFailureMessage; } at offset 0
                string msg = ReadAnsi((IntPtr)w0, 1024);
                if (msg != null && msg.Length > 1)
                    sb.Append("    thrown message: \"").Append(msg).AppendLine("\"");
                else
                {
                    string raw = ReadAnsi((IntPtr)objPtr, 512);
                    sb.Append("    thrown bytes: ").Append(Hex(w0)).Append(" / ")
                      .AppendLine(raw ?? "(non-ASCII)");
                }
            }
        }

        // Enumerate catchable types so we can see the full picture even if EI[1] is odd.
        foreach (ulong a in StackAddrs(ctx))
        {
            if (a < imgBase || a >= imgBase + 0x00A00000) continue;
            string s = Sym(a);
            if (s == null) continue;
            if (s.Contains("DescribeThrow") || s.Contains("ThrowTypeName")) continue;
            sb.Append("      <- ").AppendLine(s);
        }
        return sb.ToString();
    }

    // ---------------- windows ----------------
    static bool FindGameWindow(uint pid)
    {
        bool found = false;
        EnumWindows((h, l) =>
        {
            uint p; GetWindowThreadProcessId(h, out p);
            if (p != pid || !IsWindowVisible(h)) return true;
            var c = new StringBuilder(256); GetClassNameW(h, c, 256);
            if (c.ToString() == "Game Window")
            {
                var t = new StringBuilder(512); GetWindowTextW(h, t, 512);
                Console.WriteLine("  gameWindow=Game Window | " + t.ToString());
                found = true; return false;
            }
            return true;
        }, IntPtr.Zero);
        return found;
    }

    static bool FindCrashDialog(uint pid)
    {
        bool found = false;
        EnumWindows((h, l) =>
        {
            uint p; GetWindowThreadProcessId(h, out p);
            if (p != pid || !IsWindowVisible(h)) return true;
            var c = new StringBuilder(256); GetClassNameW(h, c, 256);
            if (c.ToString() != "#32770") return true;
            var t = new StringBuilder(512); GetWindowTextW(h, t, 512);
            if (t.ToString().IndexOf("Technical", StringComparison.OrdinalIgnoreCase) >= 0)
            {
                Console.WriteLine("  crashDialog=\"" + t.ToString() + "\"");
                found = true; return false;
            }
            return true;
        }, IntPtr.Zero);
        return found;
    }

    static int Main(string[] args)
    {
        string modName = "Bisect";
        int settle = 120;
        string extra = "-win -noaudio -novideo -nologo -xres 800 -yres 600";
        string exeDir = @"C:\Program Files\EA Games\Command and Conquer Generals Zero Hour\Command and Conquer Generals Zero Hour";
        int watchFirst = 1;

        for (int i = 0; i < args.Length; i++)
        {
            switch (args[i].ToLowerInvariant())
            {
                case "-mod": modName = args[++i]; break;
                case "-settle": settle = int.Parse(args[++i]); break;
                case "-extra": extra = args[++i]; break;
                case "-exedir": exeDir = args[++i]; break;
                case "-trace": trace = true; break;
                case "-watch": watchFirst = int.Parse(args[++i]); break;
                case "-symtest": return SymTest(exeDir);
            }
        }

        string exe = Path.Combine(exeDir, "Generals.exe");
        if (!File.Exists(exe)) { Console.WriteLine("missing exe: " + exe); return 2; }

        string userData = Path.Combine(
            Environment.GetFolderPath(Environment.SpecialFolder.MyDocuments),
            "Command and Conquer Generals Zero Hour Data");
        string crashFile = Path.Combine(userData, "ReleaseCrashInfo.txt");

        // ---- exclusive access: two concurrent runs corrupt the verdict ----
        Mutex mu = new Mutex(false, @"Global\UkrBootProbe");
        bool gotMutex;
        try { gotMutex = mu.WaitOne(TimeSpan.FromMinutes(10)); }
        catch (AbandonedMutexException) { gotMutex = true; }
        if (!gotMutex) { Console.WriteLine("RESULT: INCONCLUSIVE (probe busy)"); return 3; }

        try
        {
            // ---- clear competing instances ----
            foreach (var p in Process.GetProcessesByName("Generals"))
            {
                try { p.Kill(); p.WaitForExit(5000); } catch { }
            }
            Thread.Sleep(1200);
            if (File.Exists(crashFile)) { try { File.Delete(crashFile); } catch { } }

            var si = new STARTUPINFO();
            si.cb = Marshal.SizeOf(typeof(STARTUPINFO));
            PROCESS_INFORMATION pi;
            string cmd = "\"" + exe + "\" " + extra + " -mod " + modName;
            if (!CreateProcessW(exe, cmd, IntPtr.Zero, IntPtr.Zero, false,
                    DEBUG_ONLY_THIS_PROCESS, IntPtr.Zero, exeDir, ref si, out pi))
            {
                Console.WriteLine("CreateProcess failed: " + Marshal.GetLastWin32Error());
                return 2;
            }
            uint pid = pi.dwProcessId;
            Console.WriteLine("pid=" + pid + " cmd=" + cmd);

            hProc = pi.hProcess;
            imgBase = 0; imgPath = exe;

            var sw = Stopwatch.StartNew();
            bool crashed = false, exited = false;
            uint exitCode = 0;
            bool sawTechDialog = false, sawCrashFile = false;
            bool firstEvent = true;

            // NOTE: "a window titled 'Game Window' exists" is deliberately NOT used as a boot
            // signal. WinMain.cpp:730 creates it before GameEngine::init() parses a single INI,
            // so a window proves nothing. The only positive evidence is the NEGATIVE one:
            // the process is still alive at the end of the settle window and no crash was
            // recorded anywhere. A crash always manifests as a file or a dialog or an exit.
            while (sw.Elapsed.TotalSeconds < settle)
            {
                DEBUG_EVENT de;
                if (!WaitForDebugEvent(out de, 250))
                {
                    if (FindCrashDialog(pid)) { sawTechDialog = true; break; }
                    if (File.Exists(crashFile)) { sawCrashFile = true; break; }
                    continue;
                }

                uint cont = DBG_CONTINUE;

                switch (de.dwDebugEventCode)
                {
                    case 1: // CREATE_PROCESS
                        imgBase = (ulong)de.u.CreateProcessInfo.lpBaseOfImage.ToInt64();
                        if (de.u.CreateProcessInfo.hFile != IntPtr.Zero) CloseHandle(de.u.CreateProcessInfo.hFile);
                        symReady = SymInitialize(hProc, exeDir, false);
                        SymSetOptions(0x00000002 | 0x00000004 | 0x00000010 | 0x00000200);
                        if (symReady) SymSetSearchPath(hProc, exeDir);
                        SymLoadModuleEx(hProc, IntPtr.Zero, exe, "Generals", imgBase, 0x00A00000, IntPtr.Zero, 0);
                        if (symReady)
                        {
                            var path = new StringBuilder(1024);
                            SymGetSearchPath(hProc, path, 1024);
                            Console.WriteLine("  imageBase=" + Hex(imgBase) + " symPath=" + path.ToString());
                        }
                        break;

                    case 3: // CREATE_THREAD
                        if (de.u.CreateThread.hThread != IntPtr.Zero) CloseHandle(de.u.CreateThread.hThread);
                        break;

                    case 5: // LOAD_DLL
                        if (de.u.LoadDll.hFile != IntPtr.Zero) CloseHandle(de.u.LoadDll.hFile);
                        break;

                    case 6: // UNLOAD_DLL
                    case 4: // EXIT_THREAD
                        break;

                    case 8: // OUTPUT_DEBUG_STRING
                        break;

                    case 9: // RIP
                        break;

                    case 17: // EXIT_PROCESS
                        exited = true; exitCode = de.u.ExitProcess.dwExitCode;
                        break;

                    case 2: // EXCEPTION
                        {
                            var er = de.u.Exception.ExceptionRecord;
                            uint code = er.ExceptionCode;
                            if (firstEvent && code == EXCEPTION_BREAKPOINT) { firstEvent = false; break; }
                            firstEvent = false;

                            if (code == EXCEPTION_BREAKPOINT) break;
                            if (code == EXCEPTION_SINGLE_STEP) break;

                            if (watchFirst == 1 && !crashed)
                            {
                                // ---- capture the throwing thread's context ----
                                IntPtr th = OpenThread(0x0008 /*GET_CONTEXT*/ | 0x0002 /*SUSPEND_RESUME*/, false, de.dwThreadId);
                                CONTEXT_X86 ctx = new CONTEXT_X86();
                                bool haveCtx = false;
                                if (th != IntPtr.Zero)
                                {
                                    IntPtr cbuf = Marshal.AllocHGlobal(716);
                                    try
                                    {
                                        for (int i = 0; i < 716; i++) Marshal.WriteByte(cbuf, i, 0);
                                        Marshal.WriteInt32(cbuf, 0, (int)CONTEXT_FULL);
                                        if (GetThreadContext(th, cbuf)) { ctx = (CONTEXT_X86)Marshal.PtrToStructure(cbuf, typeof(CONTEXT_X86)); haveCtx = true; }
                                    }
                                    finally { Marshal.FreeHGlobal(cbuf); CloseHandle(th); }
                                }

                                if (code == EXCEPTION_CXX)
                                {
                                    traceCount++;
                                    ulong thrown = er.Info(2);
                                    string d = DescribeCxxThrow(er, ctx, thrown);
                                    traceLog.Add(d);
                                    if (traceLog.Count > 400) traceLog.RemoveAt(0);
                                    if (trace) Console.Write("[throw #" + traceCount + "]\n" + d);
                                }
                                else
                                {
                                    string line = "  [exc] " + Hex(code) + " at " + Hex(er.ExceptionAddress.ToInt64()) + " " + (Sym(er.ExceptionAddress.ToInt64()) ?? "");
                                    if (trace) Console.WriteLine(line);
                                    traceLog.Add(line);
                                    if (traceLog.Count > 400) traceLog.RemoveAt(0);
                                }
                            }
                            break;
                        }
                }

                ContinueDebugEvent(de.dwProcessId, de.dwThreadId, cont);

                // A crash may surface as a dialog OR a file; a throw alone does not stop us,
                // because errors are thrown-and-caught all the time during a normal load.
                if (exited) break;
                if (sawTechDialog || sawCrashFile) break;
            }

            // If the process is still running with no crash evidence after the full settle
            // window, that is the only positive boot signal available (see NOTE above).
            if (!sawTechDialog && !sawCrashFile && !exited)
            {
                if (FindCrashDialog(pid)) sawTechDialog = true;
                else if (File.Exists(crashFile)) sawCrashFile = true;
            }

            if (sawTechDialog || sawCrashFile) crashed = true;
            // A nonzero exit with no crash file still means ReleaseCrash ran (_exit(1))
            // or the process died; an exit 0 is the engine shutting down normally.
            if (exited && exitCode != 0) crashed = true;
            bool booted = !crashed && !exited;

            Console.WriteLine("  firstChanceThrows=" + traceCount);
            if (crashed && traceLog.Count > 0)
            {
                Console.WriteLine("  --- last throw witnesses ---");
                int start = Math.Max(0, traceLog.Count - 3);
                for (int i = start; i < traceLog.Count; i++) Console.Write(traceLog[i]);
            }

            if (File.Exists(crashFile))
            {
                Console.WriteLine("  --- ReleaseCrashInfo.txt ---");
                try
                {
                    foreach (string l in File.ReadAllLines(crashFile))
                        if (l.Trim().Length > 0) Console.WriteLine("  | " + l);
                }
                catch { }
            }

            try { DebugActiveProcessStop(pid); } catch { }
            try { TerminateProcess(pi.hProcess, 0); } catch { }
            try { CloseHandle(pi.hThread); } catch { }
            if (symReady) { try { SymCleanup(hProc); } catch { } }
            try { CloseHandle(pi.hProcess); } catch { }

            string verdict = booted ? "BOOTED" : (crashed ? "CRASHED" : "INCONCLUSIVE");
            if (exited) Console.WriteLine("  exited=true code=" + exitCode);
            Console.WriteLine("RESULT: " + verdict);
            return booted ? 0 : (crashed ? 1 : 3);
        }
        finally
        {
            mu.ReleaseMutex();
        }
    }

    static int SymTest(string exeDir)
    {
        string exe = Path.Combine(exeDir, "Generals.exe");
        IntPtr self = Process.GetCurrentProcess().Handle;
        hProc = self;
        symReady = SymInitialize(self, exeDir, false);
        SymSetOptions(SYMOPT_UNDNAME | SYMOPT_DEFERRED_LOADS | SYMOPT_LOAD_LINES | SYMOPT_LOAD_ANYTHING);
        if (symReady) SymSetSearchPath(self, exeDir);
        Console.WriteLine("SymInitialize=" + symReady + " err=" + Marshal.GetLastWin32Error());
        ulong b = SymLoadModuleEx(self, IntPtr.Zero, exe, "Generals", 0x400000, 0x00A00000, IntPtr.Zero, 0);
        Console.WriteLine("SymLoadModuleEx=0x" + b.ToString("X") + " err=" + Marshal.GetLastWin32Error());
        if (b == 0) return 1;
        string[] probes = { "GameEngine::init", "INI::load", "ThingFactory::init", "WeaponStore::init",
                            "INI::initFromINIMulti", "ThingFactory::newTemplate" };
        foreach (string p in probes)
        {
            ulong a = SymNameToAddr(self, p);
            Console.WriteLine((a != 0 ? "  FOUND " : "  miss  ") + p + (a != 0 ? " = 0x" + a.ToString("X8") : ""));
        }
        ulong t = SymNameToAddr(self, "GameEngine::init");
        if (t != 0) Console.WriteLine("  roundtrip GameEngine::init -> " + Sym(t));
        Console.WriteLine("--- enumerating up to 40 symbols containing 'GameEngine' ---");
        int shown = 0;
        EnumSyms(self, null, (name, addr) =>
        {
            if (shown < 40 && name.IndexOf("GameEngine", StringComparison.OrdinalIgnoreCase) >= 0)
            {
                Console.WriteLine("  " + name + " = 0x" + addr.ToString("X8"));
                shown++;
            }
        });
        Console.WriteLine("shown=" + shown);
        return 0;
    }

    delegate bool SymEnumProc(IntPtr symInfo, uint symSize, IntPtr user);
    [DllImport("dbghelp.dll", SetLastError = true, CharSet = CharSet.Ansi)]
    static extern bool SymEnumSymbols(IntPtr h, ulong baseOfDll, string mask, SymEnumProc cb, IntPtr user);

    static void EnumSyms(IntPtr h, string mask, Action<string, ulong> onSym)
    {
        SymEnumSymbols(h, 0, mask, (si, sz, u) =>
        {
            int nameLen = Marshal.ReadInt32(si, 72);
            string nm = Marshal.PtrToStringAnsi(new IntPtr(si.ToInt64() + Marshal.SizeOf(typeof(SYMBOL_INFO_HDR))), nameLen);
            ulong addr = unchecked((ulong)(long)Marshal.ReadIntPtr(si, 32));
            onSym(nm, addr);
            return true;
        }, IntPtr.Zero);
    }

    // Resolve an exact symbol name to an address. NOTE: SYMBOL_INFO.Address lives at
    // offset 32 in the x86 SYMBOL_INFO layout (after SizeOfStruct..Flags and two
    // reserved ULONG64s), which is what we read back here.
    static ulong SymNameToAddr(IntPtr h, string name)
    {
        int size = Marshal.SizeOf(typeof(SYMBOL_INFO_HDR)) + 512;
        IntPtr buf = Marshal.AllocHGlobal(size);
        try
        {
            for (int i = 0; i < size; i++) Marshal.WriteByte(buf, i, 0);
            Marshal.WriteInt32(buf, 0, Marshal.SizeOf(typeof(SYMBOL_INFO_HDR)));
            Marshal.WriteInt32(buf, 76, 512);
            if (!SymFromName(h, name, buf)) return 0;
            return unchecked((ulong)(long)Marshal.ReadIntPtr(buf, 32));
        }
        finally { Marshal.FreeHGlobal(buf); }
    }

    [DllImport("dbghelp.dll", SetLastError = true, CharSet = CharSet.Ansi)]
    static extern bool SymFromName(IntPtr h, string name, IntPtr symInfo);

    const uint SYMOPT_UNDNAME = 0x00000002;
    const uint SYMOPT_DEFERRED_LOADS = 0x00000004;
    const uint SYMOPT_LOAD_LINES = 0x00000010;
    const uint SYMOPT_LOAD_ANYTHING = 0x00000200;

    [DllImport("dbghelp.dll")]
    static extern bool SymCleanup(IntPtr h);
}
