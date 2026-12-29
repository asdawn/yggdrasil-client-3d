param([int]$Pid_, [string]$Out = "$PSScriptRoot\..\test\img\cap_pid.png", [int]$X = 60, [int]$Y = 60, [int]$W = 1100, [int]$H = 660)
Add-Type -AssemblyName System.Drawing
Add-Type @"
using System; using System.Text; using System.Runtime.InteropServices;
public class WP {
  [DllImport("user32.dll", CharSet=CharSet.Unicode)] public static extern bool EnumWindows(EnumProc cb, IntPtr l);
  [DllImport("user32.dll", CharSet=CharSet.Unicode)] public static extern int GetWindowTextW(IntPtr h, StringBuilder s, int n);
  [DllImport("user32.dll")] public static extern bool IsWindowVisible(IntPtr h);
  [DllImport("user32.dll")] public static extern uint GetWindowThreadProcessId(IntPtr h, out uint pid);
  [DllImport("user32.dll")] public static extern bool SetForegroundWindow(IntPtr h);
  [DllImport("user32.dll")] public static extern bool ShowWindow(IntPtr h, int c);
  [DllImport("user32.dll")] public static extern bool MoveWindow(IntPtr h, int x, int y, int w, int ht, bool rp);
  [DllImport("user32.dll")] public static extern bool GetWindowRect(IntPtr h, out R r);
  [StructLayout(LayoutKind.Sequential)] public struct R { public int l,t,r,b; }
  public delegate bool EnumProc(IntPtr h, IntPtr l);
  public static IntPtr Target = IntPtr.Zero;
  public static uint Want;
  public static void Find(){ EnumWindows((h,l)=>{ if(!IsWindowVisible(h)) return true;
    uint pid=0; GetWindowThreadProcessId(h,out pid); if(pid != Want) return true;
    var sb=new StringBuilder(512); GetWindowTextW(h,sb,512); if(!sb.ToString().StartsWith("Reliquia")) return true;
    Target=h; return true; }, IntPtr.Zero); }
}
"@
[WP]::Want = [uint32]$Pid_
[WP]::Find()
if ([WP]::Target -eq [IntPtr]::Zero) { Write-Output "NOT_FOUND"; exit 1 }
[WP]::ShowWindow([WP]::Target, 9) | Out-Null
[WP]::MoveWindow([WP]::Target, $X, $Y, $W, $H, $true) | Out-Null
[WP]::SetForegroundWindow([WP]::Target) | Out-Null
Start-Sleep -Milliseconds 2000
$rc = New-Object WP+R
[WP]::GetWindowRect([WP]::Target, [ref]$rc) | Out-Null
$w=$rc.r-$rc.l; $ht=$rc.b-$rc.t
$bmp = New-Object System.Drawing.Bitmap($w,$ht)
$g=[System.Drawing.Graphics]::FromImage($bmp)
$g.CopyFromScreen($rc.l,$rc.t,0,0,(New-Object System.Drawing.Size($w,$ht)))
$g.Dispose(); $bmp.Save($Out); $bmp.Dispose()
Write-Output "SAVED $Out ${w}x${ht}"
