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
  [DllImport("user32.dll")] public static extern void keybd_event(byte vk, byte sc, uint fl, IntPtr ex);
  [DllImport("user32.dll")] public static extern void mouse_event(uint fl, uint dx, uint dy, uint da, IntPtr ex);
  [DllImport("user32.dll")] public static extern bool SetCursorPos(int x, int y);
  [DllImport("user32.dll")] public static extern IntPtr GetForegroundWindow();
  [StructLayout(LayoutKind.Sequential)] public struct R { public int l,t,r,b; }
  public delegate bool EnumProc(IntPtr h, IntPtr l);
  public static IntPtr Main;
  public static void Find(){ EnumWindows((h,l)=>{ var sb=new StringBuilder(512); GetWindowTextW(h,sb,512);
    if(sb.ToString().StartsWith("Reliquia PC") && IsWindowVisible(h)) Main=h; return true; }, IntPtr.Zero); }
  public static void Focus(){   // Alt 轻点解除前台锁 → 置前 → 客户区点击确保焦点
    keybd_event(0x12,0,0,IntPtr.Zero); keybd_event(0x12,0,2,IntPtr.Zero);
    ShowWindow(Main, 5); SetForegroundWindow(Main);
    SetCursorPos(300, 300);
    mouse_event(0x0002,0,0,0,IntPtr.Zero); mouse_event(0x0004,0,0,0,IntPtr.Zero);
  }
}
"@
function Tap([byte]$vk, [int]$ms) {
  [W6]::Focus(); Start-Sleep -Milliseconds 300
  [W6]::keybd_event($vk,0,0,[IntPtr]::Zero); Start-Sleep -Milliseconds $ms
  [W6]::keybd_event($vk,0,2,[IntPtr]::Zero); Start-Sleep -Milliseconds 120
}
function Shot([string]$name) {
  try {
    [W6]::Focus(); Start-Sleep -Milliseconds 1500
    $rc = New-Object W6+R
    [W6]::GetWindowRect([W6]::Main, [ref]$rc) | Out-Null
    $w=$rc.r-$rc.l; $ht=$rc.b-$rc.t
    $bmp = New-Object System.Drawing.Bitmap($w,$ht)
    $g=[System.Drawing.Graphics]::FromImage($bmp)
    $g.CopyFromScreen($rc.l,$rc.t,0,0,(New-Object System.Drawing.Size($w,$ht)))
    $g.Dispose(); $bmp.Save("$PSScriptRoot\..\test\img\$name"); $bmp.Dispose()
    Write-Output "SAVED $name ${w}x${ht}"
  } catch { Write-Output "SHOTFAIL $name : $($_.Exception.Message)" }
}
[W6]::Find()
if ([W6]::Main -eq [IntPtr]::Zero) { Write-Output "NOT_FOUND"; exit 1 }
[W6]::ShowWindow([W6]::Main, 9) | Out-Null
[W6]::MoveWindow([W6]::Main, 40, 40, 1216, 706, $true) | Out-Null
Start-Sleep -Milliseconds 800
# 前提：全新 Godot 实例（面板初始全关）。Esc 兜底关 NPC 面板。
Tap 0x1B 100
Shot "p2_01_royalia_hud.png"          # 王都 HUD（1转、RTT、实体数）
Tap 0x57 900                            # W 北行 ≈3.5 格 → 王都传送口 (128,131)
Shot "p2_02_portal_hint.png"           # [E] 传送提示 + 旋转光环门
Tap 0x45 100                            # E 跳草原
Start-Sleep -Milliseconds 900
Shot "p2_03_grassland_enter.png"       # 统一进场序列重建后的草原
Tap 0x45 100                            # 落点 (128,129) 旁 3.16 格=回程口 → E 回王都 (128,128)
Start-Sleep -Milliseconds 900
Tap 0x53 700                            # S 南 ≈2.8 格
Tap 0x41 500                            # A 西 ≈2 格 → 命运祭司 (126,125)
Shot "p2_04_job_panel_pre.png"
Tap 0x45 100                            # E 开转职导师面板
Shot "p2_05_job_panel.png"
Tap 0x49 100                            # I 背包面板（叠开）
Shot "p2_06_bag.png"
Write-Output "SEQ DONE"
