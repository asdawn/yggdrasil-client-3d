Add-Type -AssemblyName System.Drawing
Add-Type -AssemblyName System.Windows.Forms
Add-Type @"
using System;
using System.Text;
using System.Runtime.InteropServices;
public class K {
  [DllImport("user32.dll", CharSet=CharSet.Unicode)] public static extern bool EnumWindows(EnumProc cb, IntPtr l);
  [DllImport("user32.dll", CharSet=CharSet.Unicode)] public static extern int GetWindowTextW(IntPtr h, StringBuilder s, int n);
  [DllImport("user32.dll")] public static extern bool IsWindowVisible(IntPtr h);
  [DllImport("user32.dll")] public static extern bool SetForegroundWindow(IntPtr h);
  [DllImport("user32.dll")] public static extern bool GetWindowRect(IntPtr h, out R r);
  [DllImport("user32.dll")] public static extern void keybd_event(byte vk, byte sc, uint f, IntPtr e);
  [StructLayout(LayoutKind.Sequential)] public struct R { public int l,t,r,b; }
  public delegate bool EnumProc(IntPtr h, IntPtr l);
  public static IntPtr Main;
  public static void Find(){ EnumWindows((h,l)=>{ var sb=new StringBuilder(512); GetWindowTextW(h,sb,512);
    if(IsWindowVisible(h)&&sb.ToString().StartsWith("Reliquia PC")) Main=h; return true; }, IntPtr.Zero); }
}
"@
[K]::Find()
[K]::SetForegroundWindow([K]::Main) | Out-Null
Start-Sleep -Milliseconds 400
# 用 keybd_event 发 VK_OEM_3（反引号）按下+抬起
[K]::keybd_event(0xC0, 0x29, 0, [IntPtr]::Zero)
Start-Sleep -Milliseconds 60
[K]::keybd_event(0xC0, 0x29, 2, [IntPtr]::Zero)
Start-Sleep -Milliseconds 700
$rc = New-Object K+R
[K]::GetWindowRect([K]::Main, [ref]$rc) | Out-Null
$w=$rc.r-$rc.l; $ht=$rc.b-$rc.t
$bmp = New-Object System.Drawing.Bitmap($w,$ht)
$g=[System.Drawing.Graphics]::FromImage($bmp)
$g.CopyFromScreen($rc.l,$rc.t,0,0,(New-Object System.Drawing.Size($w,$ht)))
$g.Dispose(); $bmp.Save("$PSScriptRoot\godot_keytest.png"); $bmp.Dispose()
Write-Output "SAVED"
