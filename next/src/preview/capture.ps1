Add-Type -AssemblyName System.Drawing
Add-Type @"
using System;
using System.Runtime.InteropServices;
public class Win {
  [DllImport("user32.dll", CharSet=CharSet.Unicode)] public static extern bool EnumWindows(EnumProc cb, IntPtr l);
  [DllImport("user32.dll", CharSet=CharSet.Unicode)] public static extern int GetWindowTextW(IntPtr h, System.Text.StringBuilder s, int n);
  [DllImport("user32.dll")] public static extern uint GetWindowThreadProcessId(IntPtr h, out uint pid);
  [DllImport("user32.dll")] public static extern bool IsWindowVisible(IntPtr h);
  [DllImport("user32.dll")] public static extern bool SetForegroundWindow(IntPtr h);
  [DllImport("user32.dll")] public static extern bool ShowWindow(IntPtr h, int cmd);
  [DllImport("user32.dll")] public static extern bool GetWindowRect(IntPtr h, out R r);
  [StructLayout(LayoutKind.Sequential)] public struct R { public int l,t,r,b; }
  public delegate bool EnumProc(IntPtr h, IntPtr l);
  public static IntPtr Main;
  public static void Find(uint want) {
    EnumWindows((h,l)=>{
      uint pid; GetWindowThreadProcessId(h, out pid);
      if (pid!=want || !IsWindowVisible(h)) return true;
      var sb=new System.Text.StringBuilder(512); GetWindowTextW(h,sb,512);
      R rc; GetWindowRect(h,out rc);
      if (sb.Length>3 && (rc.r-rc.l)>300) { Main=h; Console.WriteLine("found pid="+pid+" title="+sb+" rect="+rc.l+","+rc.t+","+rc.r+","+rc.b); }
      return true;
    }, IntPtr.Zero);
  }
}
"@
[Win]::Find(14700)
if ([Win]::Main -eq [IntPtr]::Zero) { Write-Output "WINDOW_NOT_FOUND"; exit 1 }
[Win]::SetForegroundWindow([Win]::Main) | Out-Null
Start-Sleep -Milliseconds 500
$rc = New-Object Win+R
[Win]::GetWindowRect([Win]::Main, [ref]$rc) | Out-Null
$w = $rc.r - $rc.l; $ht = $rc.b - $rc.t
$bmp = New-Object System.Drawing.Bitmap($w, $ht)
$g = [System.Drawing.Graphics]::FromImage($bmp)
$g.CopyFromScreen($rc.l, $rc.t, 0, 0, (New-Object System.Drawing.Size($w, $ht)))
$g.Dispose(); $bmp.Save("$PSScriptRoot\godot_shot.png"); $bmp.Dispose()
Write-Output "SAVED ${w}x${ht}"
