Add-Type -AssemblyName System.Drawing
Add-Type -AssemblyName System.Windows.Forms
Add-Type @"
using System;
using System.Runtime.InteropServices;
public class Win2 {
  [DllImport("user32.dll", CharSet=CharSet.Unicode)] public static extern bool EnumWindows(EnumProc cb, IntPtr l);
  [DllImport("user32.dll", CharSet=CharSet.Unicode)] public static extern int GetWindowTextW(IntPtr h, System.Text.StringBuilder s, int n);
  [DllImport("user32.dll")] public static extern uint GetWindowThreadProcessId(IntPtr h, out uint pid);
  [DllImport("user32.dll")] public static extern bool IsWindowVisible(IntPtr h);
  [DllImport("user32.dll")] public static extern bool SetForegroundWindow(IntPtr h);
  [DllImport("user32.dll")] public static extern bool MoveWindow(IntPtr h, int x, int y, int w, int ht, bool repaint);
  [DllImport("user32.dll")] public static extern bool GetWindowRect(IntPtr h, out R r);
  [StructLayout(LayoutKind.Sequential)] public struct R { public int l,t,r,b; }
  public delegate bool EnumProc(IntPtr h, IntPtr l);
  public static IntPtr Main;
  public static void Find(uint want) {
    EnumWindows((h,l)=>{
      uint pid; GetWindowThreadProcessId(h, out pid);
      if (pid!=want || !IsWindowVisible(h)) return true;
      var sb=new System.Text.StringBuilder(512); GetWindowTextW(h,sb,512);
      if (sb.Length>3) Main=h;
      return true;
    }, IntPtr.Zero);
  }
}
"@
[Win2]::Find(14700)
if ([Win2]::Main -eq [IntPtr]::Zero) { Write-Output "NOT_FOUND"; exit 1 }
[Win2]::MoveWindow([Win2]::Main, 40, 40, 1216, 706, $true) | Out-Null
[Win2]::SetForegroundWindow([Win2]::Main) | Out-Null
Start-Sleep -Milliseconds 600
# GM 台：` → spawnmob → 回车；再 Space 开自动战斗
[System.Windows.Forms.SendKeys]::SendWait([string][char]0x60)
Start-Sleep -Milliseconds 300
[System.Windows.Forms.SendKeys]::SendWait("spawnmob")
Start-Sleep -Milliseconds 300
[System.Windows.Forms.SendKeys]::SendWait("{ENTER}")
Start-Sleep -Milliseconds 400
[System.Windows.Forms.SendKeys]::SendWait(" ")   # Space 自动战斗
Start-Sleep -Milliseconds 1800                    # 打一会儿，攒飘字
$rc = New-Object Win2+R
[Win2]::GetWindowRect([Win2]::Main, [ref]$rc) | Out-Null
$w = $rc.r - $rc.l; $ht = $rc.b - $rc.t
$bmp = New-Object System.Drawing.Bitmap($w, $ht)
$g = [System.Drawing.Graphics]::FromImage($bmp)
$g.CopyFromScreen($rc.l, $rc.t, 0, 0, (New-Object System.Drawing.Size($w, $ht)))
$g.Dispose(); $bmp.Save("$PSScriptRoot\godot_shot2.png"); $bmp.Dispose()
Write-Output "SAVED ${w}x${ht}"
