Add-Type -Namespace N -Name U -MemberDefinition @'
[StructLayout(LayoutKind.Sequential)] public struct LII { public uint cbSize; public uint dwTime; }
[DllImport("user32.dll")] public static extern bool GetLastInputInfo(ref LII p);
[DllImport("user32.dll")] public static extern System.IntPtr GetForegroundWindow();
[DllImport("user32.dll")] public static extern uint GetWindowThreadProcessId(System.IntPtr h, out uint pid);
[DllImport("user32.dll")] public static extern bool IsIconic(System.IntPtr h);
public static uint Idle() { var p = new LII(); p.cbSize = 8; GetLastInputInfo(ref p); return unchecked((uint)System.Environment.TickCount - p.dwTime); }
'@
$procId = 0
[void][N.U]::GetWindowThreadProcessId([N.U]::GetForegroundWindow(), [ref]$procId)
$front = (Get-Process -Id $procId -ErrorAction SilentlyContinue).ProcessName
$studio = Get-Process RobloxStudioBeta -ErrorAction SilentlyContinue | Where-Object MainWindowHandle -ne 0 | Select-Object -First 1
"front=$front idleSeconds=$([math]::Round([N.U]::Idle()/1000,1)) studioMinimized=$(if($studio){[N.U]::IsIconic($studio.MainWindowHandle)}else{'closed'})"
