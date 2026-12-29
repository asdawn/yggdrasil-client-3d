Add-Type @"
using System; using System.Text; using System.Runtime.InteropServices;
public class WA {
  [DllImport("user32.dll", CharSet=CharSet.Unicode)] public static extern bool EnumWindows(EnumProc cb, IntPtr l);
  [DllImport("user32.dll", CharSet=CharSet.Unicode)] public static extern int GetWindowTextW(IntPtr h, StringBuilder s, int n);
  [DllImport("user32.dll")] public static extern bool IsWindowVisible(IntPtr h);
  [DllImport("user32.dll")] public static extern uint GetWindowThreadProcessId(IntPtr h, out uint pid);
  [DllImport("user32.dll")] public static extern bool GetWindowRect(IntPtr h, out R r);
  [StructLayout(LayoutKind.Sequential)] public struct R { public int l,t,r,b; }
  public delegate bool EnumProc(IntPtr h, IntPtr l);
  public static System.Collections.Generic.List<string> Out = new System.Collections.Generic.List<string>();
  public static void Find(){ EnumWindows((h,l)=>{ if(!IsWindowVisible(h)) return true;
    var sb=new StringBuilder(512); GetWindowTextW(h,sb,512); var t=sb.ToString();
    if(!t.StartsWith("Reliquia")) return true; uint pid=0; GetWindowThreadProcessId(h,out pid);
    var rc=new R(); GetWindowRect(h, out rc);
    Out.Add(pid+" | "+h+" | "+t+" | "+(rc.r-rc.l)+"x"+(rc.b-rc.t)); return true; }, IntPtr.Zero); }
}
"@
[WA]::Find(); [WA]::Out | ForEach-Object { Write-Output $_ }
