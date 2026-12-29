Add-Type -AssemblyName System.Drawing
Add-Type -AssemblyName System.Windows.Forms
Add-Type @"
using System;
using System.Runtime.InteropServices;
public class Win5 {
  [DllImport("user32.dll", CharSet=CharSet.Unicode)] public static extern bool EnumWindows(EnumProc cb, IntPtr l);
  [DllImport("user32.dll", CharSet=CharSet.Unicode)] public static extern int GetWindowTextW(IntPtr h, System.Text.StringBuilder s, int n);
  [DllImport("user32.dll")] public static extern bool IsWindowVisible(IntPtr h);
  [DllImport("user32.dll")] public static extern bool SetForegroundWindow(IntPtr h);
  [DllImport("user32.dll")] public static extern IntPtr GetForegroundWindow();
  [DllImport("user32.dll")] public static extern bool GetWindowRect(IntPtr h, out R r);
  [StructLayout(LayoutKind.Sequential)] public struct R { public int l,t,r,b; }
  public delegate bool EnumProc(IntPtr h, IntPtr l);
  public static IntPtr Main;
  public static void Find() {
    EnumWindows((h,l)=>{
      if (!IsWindowVisible(h)) return true;
      var sb=new System.Text.StringBuilder(512); GetWindowTextW(h,sb,512);
      if (sb.ToString().StartsWith("Reliquia PC")) Main=h;
      return true;
    }, IntPtr.Zero);
  }
}
"@
function Act {
  [Win5]::SetForegroundWindow([Win5]::Main) | Out-Null
  Start-Sleep -Milliseconds 350
  return [Win5]::GetForegroundWindow() -eq [Win5]::Main
}
function SendGm([string]$cmd) {
  $ok=Act
  [System.Windows.Forms.SendKeys]::SendWait([string][char]0x60)
  Start-Sleep -Milliseconds 350
  [System.Windows.Forms.SendKeys]::SendWait($cmd)
  Start-Sleep -Milliseconds 250
  [System.Windows.Forms.SendKeys]::SendWait("{ENTER}")
  Start-Sleep -Milliseconds 700
}
[Win5]::Find()
if ([Win5]::Main -eq [IntPtr]::Zero) { Write-Output "NOT_FOUND"; exit 1 }
SendGm "killnearest"     # 先清掉贴脸的凶手
SendGm "killnearest"
$ok=Act; [System.Windows.Forms.SendKeys]::SendWait("r")   # 复活
Start-Sleep -Milliseconds 900
SendGm "spawnmob"        # 拉一只最低级怪到脚下
SendGm "heal"
$ok=Act; [System.Windows.Forms.SendKeys]::SendWait(" ")   # 自动战斗
Start-Sleep -Milliseconds 2200
$rc = New-Object Win5+R
[Win5]::GetWindowRect([Win5]::Main, [ref]$rc) | Out-Null
$w = $rc.r - $rc.l; $ht = $rc.b - $rc.t
$bmp = New-Object System.Drawing.Bitmap($w, $ht)
$g = [System.Drawing.Graphics]::FromImage($bmp)
$g.CopyFromScreen($rc.l, $rc.t, 0, 0, (New-Object System.Drawing.Size($w, $ht)))
$g.Dispose(); $bmp.Save("$PSScriptRoot\godot_shot5.png"); $bmp.Dispose()
Write-Output "SAVED ${w}x${ht}"
