Add-Type -AssemblyName System.Drawing
Add-Type @"
using System;
using System.Text;
using System.Runtime.InteropServices;
public class W6 {
  [DllImport("user32.dll", CharSet=CharSet.Unicode)] public static extern bool EnumWindows(EnumProc cb, IntPtr l);
  [DllImport("user32.dll", CharSet=CharSet.Unicode)] public static extern int GetWindowTextW(IntPtr h, StringBuilder s, int n);
  [DllImport("user32.dll")] public static extern bool IsWindowVisible(IntPtr h);
  [DllImport("user32.dll")] public static extern bool SetForegroundWindow(IntPtr h);
  [DllImport("user32.dll")] public static extern bool ShowWindow(IntPtr h, int c);
  [DllImport("user32.dll")] public static extern bool MoveWindow(IntPtr h, int x, int y, int w, int ht, bool rp);
  [DllImport("user32.dll")] public static extern bool GetWindowRect(IntPtr h, out R r);
  [StructLayout(LayoutKind.Sequential)] public struct R { public int l,t,r,b; }
  public delegate bool EnumProc(IntPtr h, IntPtr l);
  public static IntPtr Main;
  public static void Find(){ EnumWindows((h,l)=>{ var sb=new StringBuilder(512); GetWindowTextW(h,sb,512);
    if(sb.ToString().StartsWith("Reliquia PC")) Main=h; return true; }, IntPtr.Zero); }
}
"@
[W6]::Find()
if ([W6]::Main -eq [IntPtr]::Zero) { Write-Output "NOT_FOUND"; exit 1 }
[W6]::ShowWindow([W6]::Main, 9) | Out-Null
[W6]::MoveWindow([W6]::Main, 40, 40, 1216, 706, $true) | Out-Null
[W6]::SetForegroundWindow([W6]::Main) | Out-Null
Start-Sleep -Milliseconds 2500
$rc = New-Object W6+R
[W6]::GetWindowRect([W6]::Main, [ref]$rc) | Out-Null
$w=$rc.r-$rc.l; $ht=$rc.b-$rc.t
$bmp = New-Object System.Drawing.Bitmap($w,$ht)
$g=[System.Drawing.Graphics]::FromImage($bmp)
$g.CopyFromScreen($rc.l,$rc.t,0,0,(New-Object System.Drawing.Size($w,$ht)))
$g.Dispose(); $bmp.Save("$PSScriptRoot\godot_shot6.png"); $bmp.Dispose()
Write-Output "SAVED ${w}x${ht}"
