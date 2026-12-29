Add-Type -AssemblyName System.Drawing
Add-Type -AssemblyName System.Windows.Forms
Add-Type @"
using System;
using System.Runtime.InteropServices;
public class Win4 {
  [DllImport("user32.dll", CharSet=CharSet.Unicode)] public static extern bool EnumWindows(EnumProc cb, IntPtr l);
  [DllImport("user32.dll", CharSet=CharSet.Unicode)] public static extern int GetWindowTextW(IntPtr h, System.Text.StringBuilder s, int n);
  [DllImport("user32.dll")] public static extern uint GetWindowThreadProcessId(IntPtr h, out uint pid);
  [DllImport("user32.dll")] public static extern bool IsWindowVisible(IntPtr h);
  [DllImport("user32.dll")] public static extern bool SetForegroundWindow(IntPtr h);
  [DllImport("user32.dll")] public static extern IntPtr GetForegroundWindow();
  [DllImport("user32.dll")] public static extern bool GetWindowRect(IntPtr h, out R r);
  [StructLayout(LayoutKind.Sequential)] public struct R { public int l,t,r,b; }
  public delegate bool EnumProc(IntPtr h, IntPtr l);
  public static IntPtr Main;
  public static void Find() {
    EnumWindows((h,l)=>{
      uint pid; GetWindowThreadProcessId(h, out pid);
      if (!IsWindowVisible(h)) return true;
      var sb=new System.Text.StringBuilder(512); GetWindowTextW(h,sb,512);
      if (sb.ToString().StartsWith("Reliquia PC")) Main=h;
      return true;
    }, IntPtr.Zero);
  }
}
"@
[Win4]::Find()
if ([Win4]::Main -eq [IntPtr]::Zero) { Write-Output "NOT_FOUND"; exit 1 }
function Act() {
  [Win4]::SetForegroundWindow([Win4]::Main) | Out-Null
  Start-Sleep -Milliseconds 350
  return [Win4]::GetForegroundWindow() -eq [Win4]::Main
}
$ok=Act; if (-not $ok) { Write-Output "FOCUS_FAIL" }
[System.Windows.Forms.SendKeys]::SendWait("r")          # 复活
Start-Sleep -Milliseconds 900
$ok=Act; if (-not $ok) { Write-Output "FOCUS_FAIL2" }
[System.Windows.Forms.SendKeys]::SendWait([string][char]0x60)  # GM 台
Start-Sleep -Milliseconds 400
[System.Windows.Forms.SendKeys]::SendWait("spawnmob")
Start-Sleep -Milliseconds 300
[System.Windows.Forms.SendKeys]::SendWait("{ENTER}")
Start-Sleep -Milliseconds 700
$ok=Act; if (-not $ok) { Write-Output "FOCUS_FAIL3" }
[System.Windows.Forms.SendKeys]::SendWait(" ")          # Space 自动战斗
Start-Sleep -Milliseconds 2500
$rc = New-Object Win4+R
[Win4]::GetWindowRect([Win4]::Main, [ref]$rc) | Out-Null
$w = $rc.r - $rc.l; $ht = $rc.b - $rc.t
$bmp = New-Object System.Drawing.Bitmap($w, $ht)
$g = [System.Drawing.Graphics]::FromImage($bmp)
$g.CopyFromScreen($rc.l, $rc.t, 0, 0, (New-Object System.Drawing.Size($w, $ht)))
$g.Dispose(); $bmp.Save("$PSScriptRoot\godot_shot4.png"); $bmp.Dispose()
Write-Output "SAVED ${w}x${ht}"
