Add-Type @"
using System;
using System.Text;
using System.Runtime.InteropServices;
public class E2 {
  [DllImport("user32.dll")] public static extern bool EnumWindows(EnumProc cb, IntPtr l);
  [DllImport("user32.dll")] public static extern int GetWindowTextW(IntPtr h, StringBuilder s, int n);
  [DllImport("user32.dll")] public static extern uint GetWindowThreadProcessId(IntPtr h, out uint pid);
  [DllImport("user32.dll")] public static extern bool IsWindowVisible(IntPtr h);
  [DllImport("user32.dll")] public static extern int GetClassNameW(IntPtr h, StringBuilder s, int n);
  [DllImport("user32.dll")] public static extern bool GetWindowRect(IntPtr h, out R r);
  [StructLayout(LayoutKind.Sequential)] public struct R { public int l,t,r,b; }
  public delegate bool EnumProc(IntPtr h, IntPtr l);
  public static void Run() {
    EnumWindows((h,l)=>{
      uint pid; GetWindowThreadProcessId(h, out pid);
      if (pid!=6596 && pid!=14700) return true;
      var sb=new StringBuilder(512); int n=GetWindowTextW(h,sb,512);
      var cn=new StringBuilder(256); GetClassNameW(h,cn,256);
      R rc; GetWindowRect(h,out rc);
      Console.WriteLine(pid+" vis="+IsWindowVisible(h)+" len="+n+" cls="+cn+" title="+sb+" rect="+rc.l+","+rc.t+","+rc.r+","+rc.b);
      return true;
    }, IntPtr.Zero);
  }
}
"@
[E2]::Run()
