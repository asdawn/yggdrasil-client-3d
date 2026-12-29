param([int]$Pid_, [int]$RelX = 300, [int]$RelY = 480, [string]$Out = "")
Add-Type -AssemblyName System.Drawing
Add-Type @"
using System; using System.Text; using System.Runtime.InteropServices;
public class WC {
  [DllImport("user32.dll", CharSet=CharSet.Unicode)] public static extern bool EnumWindows(EnumProc cb, IntPtr l);
  [DllImport("user32.dll", CharSet=CharSet.Unicode)] public static extern int GetWindowTextW(IntPtr h, StringBuilder s, int n);
  [DllImport("user32.dll")] public static extern bool IsWindowVisible(IntPtr h);
  [DllImport("user32.dll")] public static extern uint GetWindowThreadProcessId(IntPtr h, out uint pid);
  [DllImport("user32.dll")] public static extern bool SetForegroundWindow(IntPtr h);
  [DllImport("user32.dll")] public static extern bool GetWindowRect(IntPtr h, out R r);
  [DllImport("user32.dll")] public static extern bool SetCursorPos(int x, int y);
  [DllImport("user32.dll")] public static extern void mouse_event(uint f, uint d, int x, int y, uint e);
  [StructLayout(LayoutKind.Sequential)] public struct R { public int l,t,r,b; }
  public delegate bool EnumProc(IntPtr h, IntPtr l);
  public static IntPtr Target = IntPtr.Zero;
  public static uint Want;
  public static void Find(){ EnumWindows((h,l)=>{ if(!IsWindowVisible(h)) return true;
    uint pid=0; GetWindowThreadProcessId(h,out pid); if(pid != Want) return true;
    var sb=new StringBuilder(512); GetWindowTextW(h,sb,512); if(!sb.ToString().StartsWith("Reliquia")) return true;
    Target=h; return true; }, IntPtr.Zero); }
  public static R Rc;
  public static void Click(int rx,int ry){ SetForegroundWindow(Target); GetWindowRect(Target,out Rc);
    SetCursorPos(Rc.l+rx, Rc.t+ry);
    mouse_event(0x0002,0,0,0,0); System.Threading.Thread.Sleep(60); mouse_event(0x0004,0,0,0,0); }
}
"@
[WC]::Want = [uint32]$Pid_
[WC]::Find()
if ([WC]::Target -eq [IntPtr]::Zero) { Write-Output "NOT_FOUND"; exit 1 }
[WC]::Click($RelX,$RelY)
Start-Sleep -Milliseconds 2500
if ($Out -ne "") {
  $rc = New-Object WC+R
  [WC]::GetWindowRect([WC]::Target, [ref]$rc) | Out-Null
  $w=$rc.r-$rc.l; $ht=$rc.b-$rc.t
  $bmp = New-Object System.Drawing.Bitmap($w,$ht)
  $g=[System.Drawing.Graphics]::FromImage($bmp)
  $g.CopyFromScreen($rc.l,$rc.t,0,0,(New-Object System.Drawing.Size($w,$ht)))
  $g.Dispose(); $bmp.Save($Out); $bmp.Dispose()
  Write-Output "SAVED $Out ${w}x${ht}"
}
