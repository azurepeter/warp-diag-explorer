param([string]$Out = (Join-Path $PSScriptRoot 'out'))
# Builds synthetic Windows and macOS warp-diag zips for testing the explorer.
# Everything in them is made up; never add a real diag to this repo.
$ErrorActionPreference = 'Stop'
New-Item -ItemType Directory -Force $Out | Out-Null
Add-Type -AssemblyName System.IO.Compression, System.IO.Compression.FileSystem

function New-Zip([string]$path, [hashtable]$files) {
  if (Test-Path $path) { Remove-Item $path }
  $zip = [IO.Compression.ZipFile]::Open($path, 'Create')
  foreach ($k in $files.Keys) {
    $e = $zip.CreateEntry($k, [IO.Compression.CompressionLevel]::Optimal)
    $w = New-Object IO.StreamWriter($e.Open(), (New-Object Text.UTF8Encoding($false)))
    $w.Write($files[$k]); $w.Dispose()
  }
  $zip.Dispose()
}
function T([datetime]$d) { $d.ToUniversalTime().ToString("yyyy-MM-dd'T'HH:mm:ss.fff'Z'") }
function L($d, $lv, $loc, $msg) { '{0} {1,5} {2}: {3}' -f (T $d), $lv, $loc, $msg }
$guid = { [guid]::NewGuid().ToString() }

# ---------------- Windows ----------------
$b = [datetime]::SpecifyKind([datetime]'2026-12-10T09:00:00', 'Utc')
$d = New-Object Collections.Generic.List[string]
$d.Add((L $b 'INFO' 'warp::warp_service' 'Starting WarpService pid=4412 run_id=x'))
$d.Add((L $b.AddMilliseconds(1) 'INFO' 'warp::warp_service' 'Version: 2026.9.3927.0'))
for ($m = 0; $m -lt 120; $m += 4) {
  $t = $b.AddMinutes($m + 2)
  $d.Add((L $t 'INFO' 'warp_connection::tunnel' 'Initiate WARP connection protocol=Masque'))
  $d.Add((L $t.AddSeconds(5) 'DEBUG' 'warp::happy_eyeballs' 'Happy eyeballs to 162.159.197.2:443 failed: Os { code: 10013, kind: PermissionDenied, message: "An attempt was made to access a socket in a way forbidden by its access permissions. (os error 10013)" }'))
  $d.Add((L $t.AddSeconds(6) 'WARN' 'warp::happy_eyeballs' 'All Happy Eyeballs checks failed'))
  $d.Add((L $t.AddSeconds(7) 'INFO' 'actor_connection::controller' 'Disconnected { reason: HappyEyeballsFailed }'))
}
$d.Add((L $b.AddMinutes(1) 'ERROR' 'dns_proxy::listener' 'Unable to bind local UDP socket error=Os { code: 10048, kind: AddrInUse, message: "Only one usage of each socket address is normally permitted. (os error 10048)" }'))
$d.Add((L $b.AddMinutes(1).AddSeconds(2) 'WARN' 'dns_proxy::check' 'DNS connectivity check failed to resolve host="warp-svc."'))
$d.Add((L $b.AddMinutes(3) 'WARN' 'warp_api_client' 'Request failed err=invalid peer certificate: UnknownIssuer'))
$half = [int]($d.Count / 2)
$win = @{
  'warp-debugging-info-20261210-110000/platform.txt' = "windows`r`n"
  'warp-debugging-info-20261210-110000/version.txt' = "2026.9.3927.0`r`n"
  'warp-debugging-info-20261210-110000/warp-status.txt' = "Ok(Disconnected { reason: HappyEyeballsFailed })`r`n"
  'warp-debugging-info-20261210-110000/date.txt' = "Thu, 10 Dec 2026 11:00:00 +0000`r`n"
  'warp-debugging-info-20261210-110000/daemon.1.log' = ($d[0..($half-1)] -join "`r`n") + "`r`n"
  'warp-debugging-info-20261210-110000/daemon.log' = ($d[$half..($d.Count-1)] -join "`r`n") + "`r`n"
  'warp-debugging-info-20261210-110000/gui-log.log' = "2026-12-10 09:02:01.123 [ERROR] Failed to connect to daemon: IPC error`r`n2026-12-10 09:02:03.200 [INFO] Retrying daemon connection`r`n2026-12-10 09:02:05.300 [ERROR] Failed to connect to daemon: IPC error`r`n2026-12-10 09:02:07.300 [ERROR] Failed to connect to daemon: IPC error`r`n2026-12-10 09:02:09.300 [ERROR] Failed to connect to daemon: IPC error`r`n2026-12-10 09:02:11.300 [ERROR] Failed to connect to daemon: IPC error`r`n"
  'warp-debugging-info-20261210-110000/installed_applications.txt' = "Microsoft Edge 131.0`r`nGlobalProtect 6.2.1`r`nZscaler 4.4.0.300`r`nCloudflare WARP 2026.9.3927.0`r`n"
  'warp-debugging-info-20261210-110000/msi-installer.log' = "=== Verbose logging started: 10/12/2026  08:55:01  Build type: SHIP UNICODE 5.00.10011.00 ===`r`nMSI (s) (A4:B8) [08:55:40:123]: Product: Cloudflare WARP -- Error 1603. Installation failed.`r`nAction ended 08:55:40: InstallFinalize. Return value 3.`r`n"
  'warp-debugging-info-20261210-110000/ipconfig.txt' = "Windows IP Configuration`r`n`r`nEthernet adapter Ethernet:`r`n   IPv4 Address. . . . : 10.0.0.5`r`n"
  'warp-debugging-info-20261210-110000/v4interfaces.txt' = "Idx Met MTU State Name`r`n 12 25 1500 connected Ethernet`r`n"
  'warp-debugging-info-20261210-110000/connectivity.txt' = "====================================================================`r`nTrace Result`r`n====================================================================`r`n`r`nInside Tunnel`r`n-------------`r`nError Tracing 'connectivity.cloudflareclient.com' via 162.159.137.65:`r`nreqwest::Error { kind: Request, source: Os { code: 10013, kind: PermissionDenied, message: `"os error 10013`" } }`r`n"
  'warp-debugging-info-20261210-110000/warp-dns-fallbacks.txt' = ""
  'warp-debugging-info-20261210-110000/sysinfo.json' = '{"uptime": 4100000, "long_os_version": "Windows 11 Enterprise 23H2", "kernel_version": "26100", "host_name": "PC-TEST01", "total_memory": 17179869184}'
  'warp-debugging-info-20261210-110000/warp-settings.txt' = "Merged configuration:`r`n(network policy)`tMode: WarpWithDnsOverHttps`r`n(network policy)`tWARP tunnel protocol: MASQUE`r`n"
}
New-Zip (Join-Path $Out 'windows.zip') $win

# ---------------- macOS (new client) ----------------
$b = [datetime]::SpecifyKind([datetime]'2026-12-10T08:00:00', 'Utc')
$d = New-Object Collections.Generic.List[string]
$d.Add((L $b 'INFO' 'warp::warp_service' 'Starting WarpService pid=301 run_id=a'))
$d.Add((L $b.AddMilliseconds(1) 'INFO' 'warp::warp_service' 'Version: 2026.8.2115.0'))
for ($s = 10; $s -lt 1800; $s += 20) { $d.Add((L $b.AddSeconds($s) 'DEBUG' 'actor_ipc::dispatch' ('Ipc request: ' + (& $guid) + '; GetDaemonStatus'))) }
$d.Add((L $b.AddMinutes(30) 'INFO' 'warp_svc' 'Service stopped exit_code=Ok(())'))
$d.Add((L $b.AddMinutes(31) 'INFO' 'warp::warp_service' 'Starting WarpService pid=877 run_id=b'))
$d.Add((L $b.AddMinutes(31).AddMilliseconds(1) 'INFO' 'warp::warp_service' 'Version: 2026.9.3927.0'))
for ($s = 0; $s -lt 600; $s += 15) { $d.Add((L $b.AddMinutes(32).AddSeconds($s) 'DEBUG' 'actor_ipc::dispatch' ('Ipc request: ' + (& $guid) + '; GetDaemonStatus'))) }
$d.Add((L $b.AddMinutes(42) 'ERROR' 'warp::main_loop' "thread 'tokio-runtime-worker' panicked at src/tunnel/masque.rs:412:9:"))
$d.Add('called `Option::unwrap()` on a `None` value')
$d.Add((L $b.AddMinutes(44) 'INFO' 'warp::warp_service' 'Starting WarpService pid=902 run_id=c'))
$d.Add((L $b.AddMinutes(44).AddMilliseconds(1) 'INFO' 'warp::warp_service' 'Version: 2026.9.3927.0'))
$d.Add((L $b.AddMinutes(45) 'WARN' 'dns_proxy::resolver' 'DoH request failed: hyper::Error(Connect, ConnectError("tcp connect error"))'))
$g = @(
  '2026-12-10T08:00:05Z [INFO][2600.AppManager.start]App version 2026.8.2115.0'
  '2026-12-10T08:31:02Z [ERROR][2600.WarpIPC.connect]IPC error: daemon not available'
  '2026-12-10T08:31:04Z [ERROR][2600.WarpIPC.connect]IPC error: daemon not available'
  '2026-12-10T08:31:06Z [ERROR][2600.WarpIPC.connect]IPC error: daemon not available'
  '2026-12-10T08:31:08Z [ERROR][2600.WarpIPC.connect]IPC error: daemon not available'
  '2026-12-10T08:31:10Z [ERROR][2600.WarpIPC.connect]IPC error: daemon not available'
  '2026-12-10T08:40:00Z [INFO][2600.AppManager.workspaceWillSleep]Sleep machine. WarpIPC Status:Disconnected'
) -join "`n"
$mac = @{
  'platform.txt' = "macOS`n"
  'version.txt' = "Version: 2026.9.3927.0`n`nCommit: abc`n"
  'warp-status.txt' = "Ok(Connected { network_health: NetworkHealthy })`n"
  'date.txt' = "Thu, 10 Dec 2026 09:00:00 +0000`n"
  'daemon.log' = ($d -join "`n") + "`n"
  'gui-log.log' = $g + "`n"
  'sw-vers.txt' = "ProductName:`tmacOS`nProductVersion:`t15.2`n"
  'scutil-dns.txt' = "DNS configuration`n"
  'system-extension-diagnostics.txt' = "1 extension(s)`n--- com.apple.system_extension.network_extension`nenabled active teamID bundleID (version) name [state]`n`t`tABCDE12345 com.cloudflare.1dot1dot1dot1.macos.warp.daemon (2026.9.3927.0/2026.9.3927.0) Cloudflare WARP [activated waiting for user]`n"
  'resolv.conf' = "search corp.example.com bad!domain`nnameserver 127.0.2.2`n"
  'warp-dns-stats.txt' = "Queries: 120`nAverage Duration: 210.00ms`nSuccess: 70.0%`nTimed Out: 22.0%`n"
  'ps.txt' = "USER PID COMMAND`nroot 55 /Applications/Tailscale.app/Contents/MacOS/Tailscale`nroot 66 /usr/sbin/mDNSResponder`n"
  'sysinfo.json' = '{"uptime": 86400, "distribution_id": "macos", "kernel_version": "24.2.0", "host_name": "mac-test.local"}'
}
New-Zip (Join-Path $Out 'macnew.zip') $mac
Get-ChildItem $Out -Filter *.zip | Select-Object Name, Length
