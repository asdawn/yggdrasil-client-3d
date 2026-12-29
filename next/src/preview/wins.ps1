Add-Type @"
using System;
using System.Text;
using System.Runtime.InteropServices;
public class E {
  [DllImport("user32.dll")] public static extern bool EnumWindows(EnumProc cb, IntPtr l);
  [DllImport("user32.dll")] public static extern int GetWindowTextW(IntPtr h, StringBuilder s, int n);
  [DllImport("user32.dll")] public static extern uint GetWindowThreadProcessId(IntPtr h, out uint pid);
  [DllImport("user32.dll")] public static extern bool IsWindowVisible(IntPtr h);
  public delegate bool EnumProc(IntPtr h, IntPtr l);
  public static void Run(uint want) {
    EnumWindows((h,l)=>{
      uint pid; GetWindowThreadProcessId(h, out pid);
      var sb = new StringBuilder(256); GetWindowTextW(h, sb, 256);
      if (pid==want && sb.Length>0) Console.WriteLine(pid+" ["+(IsWindowVisible(h)?"VIS":"HID")+"] "+sb);
      return true;
    }, IntPtr.Zero);
  }
}
"@
[E]::Run(6596); [E]::Run(14700)
