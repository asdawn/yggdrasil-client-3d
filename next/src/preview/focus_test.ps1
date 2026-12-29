Add-Type @"
using System;
using System.Text;
using System.Runtime.InteropServices;
public class F {
  [DllImport("user32.dll", CharSet=CharSet.Unicode)] public static extern bool EnumWindows(EnumProc cb, IntPtr l);
  [DllImport("user32.dll", CharSet=CharSet.Unicode)] public static extern int GetWindowTextW(IntPtr h, StringBuilder s, int n);
  [DllImport("user32.dll")] public static extern bool IsWindowVisible(IntPtr h);
  [DllImport("user32.dll")] public static extern IntPtr GetForegroundWindow();
  [DllImport("user32.dll")] public static extern bool SetForegroundWindow(IntPtr h);
  [DllImport("user32.dll")] public static extern uint GetWindowThreadProcessId(IntPtr h, out uint pid);
  [DllImport("user32.dll")] public static extern uint GetCurrentThreadId();
  [DllImport("user32.dll")] public static extern bool AttachThreadInput(uint a, uint b, bool f);
  [DllImport("user32.dll")] public static extern bool BringWindowToTop(IntPtr h);
  [DllImport("user32.dll")] public static extern bool ShowWindow(IntPtr h, int c);
  public delegate bool EnumProc(IntPtr h, IntPtr l);
  public static IntPtr Main;
  public static string Title(IntPtr h){ var sb=new StringBuilder(512); GetWindowTextW(h,sb,512); return sb.ToString(); }
  public static void Find(){ EnumWindows((h,l)=>{ if(IsWindowVisible(h)&&Title(h).StartsWith("Reliquia PC")) Main=h; return true; }, IntPtr.Zero); }
  public static bool ForceFocus(IntPtr target){
    IntPtr fg = GetForegroundWindow();
    uint t1; uint fgPid=GetWindowThreadProcessId(fg, out t1);
    uint t2 = GetWindowThreadProcessId(target, out t1);
    uint cur = GetCurrentThreadId();
    AttachThreadInput(cur, t2, true);
    AttachThreadInput(cur, t2, true);
    BringWindowToTop(target); ShowWindow(target, 9);
    bool ok = SetForegroundWindow(target);
    AttachThreadInput(cur, t2, false);
    return ok;
  }
}
"@
[F]::Find()
if ([F]::Main -eq [IntPtr]::Zero) { Write-Output "NOT_FOUND"; exit 1 }
Write-Output ("fg before: [" + [F]::Title([F]::GetForegroundWindow()) + "]")
$ok=[F]::ForceFocus([F]::Main)
Start-Sleep -Milliseconds 500
Write-Output ("setforeground=" + $ok + "  fg after: [" + [F]::Title([F]::GetForegroundWindow()) + "]  game=" + [F]::Title([F]::Main))
