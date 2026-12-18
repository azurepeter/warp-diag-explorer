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

# ---------------- Windows: connected, but the tunnel keeps dropping (made-up values) ----------------
# Also carries the patterns a healthy Windows client shows that must NOT be reported as faults:
# the outside-tunnel trace to the tunnel's own endpoint refused with 10013, an IPv6 trace with no route,
# snapshot clean-up "Access is denied", and an app process that logged the previous version before an upgrade.
$b = [datetime]::SpecifyKind([datetime]'2026-12-10T08:00:00', 'Utc')
$d = New-Object Collections.Generic.List[string]
$d.Add((L $b 'INFO' 'warp::warp_service' 'Starting WarpService pid=5120 run_id=x'))
$d.Add((L $b.AddMilliseconds(1) 'INFO' 'warp::warp_service' 'Version: 2026.9.4083.0'))
for ($s = 60; $s -lt 3600; $s += 100) {
  $t = $b.AddSeconds($s)
  $d.Add((L $t 'INFO' 'warp_connection::tunnel' 'Initiate WARP connection protocol=Wireguard'))
  $d.Add((L $t.AddSeconds(2) 'INFO' 'actor_connection::handler' 'Connection startup completed'))
  $d.Add((L $t.AddSeconds(20) 'DEBUG' 'actor_connection::network' 'Routes changed: 109 in the last 30 seconds'))
  $d.Add((L $t.AddSeconds(21) 'DEBUG' 'actor_connection::handler' 'Aborted connection driver task tunnel_connection_result=None'))
  $d.Add((L $t.AddSeconds(21) 'INFO' 'warp_connection::wintun' 'Shutting down the wintun tunnel'))
  $d.Add((L $t.AddSeconds(22) 'ERROR' 'actor_connection::handler' 'Connection experienced runtime error error=TunnelError(TunDriverStopped)'))
  $d.Add((L $t.AddSeconds(22) 'DEBUG' 'actor_connection::handler' 'Reconnecting on connection failure failure=Tunnel'))
  $d.Add((L $t.AddSeconds(22) 'WARN' 'actor_ipc::broadcast' 'IPC client broadcast queue full; dropping id=00000000-0000-0000-0000-000000000000'))
  $d.Add((L $t.AddSeconds(23) 'INFO' 'actor_connection::controller' 'Disconnecting before reconnect reason=NetworkChanged'))
}
$d.Add((L $b.AddMinutes(30) 'WARN' 'connectivity_check' 'Network trace failed error=ReqwestError(reqwest::Error { kind: Request, url: "https://engage.cloudflareclient.com/cdn-cgi/trace", source: ConnectError("tcp connect error", 162.159.193.5:443, Os { code: 10013, kind: PermissionDenied, message: "An attempt was made to access a socket in a way forbidden by its access permissions." }) })'))
$snap = (L $b.AddMinutes(5) 'ERROR' 'utilities::fs::limit' 'Capturing snapshots: Failed to delete diagnostic file err=Os { code: 5, kind: PermissionDenied, message: "Access is denied." } file_path="C:\\ProgramData\\Cloudflare\\snapshots\\example.log"')
$trace = { param($via, $ok, $err)
  if ($ok) { "Trace 'https://engage.cloudflareclient.com/cdn-cgi/trace' via ${via}:`r`n`tfl=1`r`n`th=engage.cloudflareclient.com`r`n`twarp=off`r`n`r`n" }
  else { "Error Tracing 'engage.cloudflareclient.com' via ${via}:`r`nreqwest::Error { kind: Request, source: ConnectError(`"tcp connect error`", $err) }`r`n`r`n" } }
$conn = "`r`n====================================================================`r`nTunnel Endpoint`r`n====================================================================`r`n`r`n162.159.193.5`r`n`r`n" +
  "====================================================================`r`nTrace Result`r`n====================================================================`r`n`r`nInside Tunnel`r`n-------------`r`n`r`n" +
  "Trace 'https://connectivity.cloudflareclient.com/cdn-cgi/trace' via 162.159.138.65:`r`n`tfl=1`r`n`twarp=on`r`n`r`nOutside Tunnel`r`n--------------`r`n`r`n" +
  (& $trace '2606:4700:102::3' $false 'Os { code: 10051, kind: NetworkUnreachable, message: "A socket operation was attempted to an unreachable network." }') +
  (& $trace '162.159.193.5' $false 'Os { code: 10013, kind: PermissionDenied, message: "An attempt was made to access a socket in a way forbidden by its access permissions." }') +
  (& $trace '162.159.192.1' $true '')
$gui = @(
  '2026-12-09T07:00:00Z|INFO|VersionInfo: version=2026.9.3927.0 |Warp.UI.App|'
  '2026-12-09T07:00:01Z|INFO|AppSettings: {'
  '  "theme": "system"'
  '}'
  '2026-12-09T07:00:02Z|INFO|Daemon session ID: 1 GUI session ID: 1 |Warp.UI.IPC.Connection.WarpConnection|'
  '[2026-12-10T07:55:00.100Z][INFO][7300.file.start] Log started, build: 2026.9.4083.0'
  '[2026-12-10T07:55:00.200Z][INFO][7300] VersionInfo: version=2026.9.4083.0'
  '[2026-12-10T07:55:01.000Z][INFO][7300] IPCManager: received status update from daemon: DaemonStatus.connected'
) -join "`r`n"
$wl = @{
  'platform.txt' = "windows`r`n"
  'version.txt' = "2026.9.4083.0`r`n"
  'warp-status.txt' = "Ok(Connected { network_health: NetworkHealthy, edge_connection_source_ip: Some(192.0.2.10) })`r`n"
  'date.txt' = "Thu, 10 Dec 2026 09:05:00 +0000`r`n"
  'daemon.log' = ($d -join "`r`n") + "`r`n"
  'snapshots-collection.log' = $snap + "`r`n"
  'gui-log-testuser.log' = $gui + "`r`n"
  'processes.txt' = " Id ParentId Name StartTime`r`n 5120 1200 warp-svc.exe 10/12/2026 07:59:59`r`n 7300 6100 Cloudflare WARP.exe 10/12/2026 07:55:00`r`n"
  'connectivity.txt' = $conn
  'sysinfo.json' = '{"uptime": 90000, "long_os_version": "Windows 11 Pro 24H2", "kernel_version": "26200", "host_name": "PC-TEST02", "total_memory": 17179869184}'
}
New-Zip (Join-Path $Out 'winloop.zip') $wl

# ---------------- Windows: diag caught between tunnel-adapter drops (made-up values) ----------------
# Only 5 TunDriverStopped drops, all in the half hour before the diag (too few for the tunnel-loop finding), and the
# diag ran 60 s after the last one: the not-connected finding should name the drops (2026-12-18 sample).
$b = [datetime]::SpecifyKind([datetime]'2026-12-10T08:30:00', 'Utc')
$d = New-Object Collections.Generic.List[string]
$d.Add((L $b 'INFO' 'warp::warp_service' 'Starting WarpService pid=5130 run_id=y'))
$d.Add((L $b.AddMilliseconds(1) 'INFO' 'warp::warp_service' 'Version: 2026.9.4083.0'))
foreach ($s in 600, 900, 1200, 1500, 2050) {
  $t = $b.AddSeconds($s)
  $d.Add((L $t 'INFO' 'actor_connection::handler' 'Connection startup completed'))
  $d.Add((L $t.AddSeconds(200) 'WARN' 'actor_connection::handler' 'Connection experienced runtime error error=TunnelError(TunDriverStopped)'))
}
$wd = @{
  'platform.txt' = "windows`r`n"
  'version.txt' = "2026.9.4083.0`r`n"
  'warp-status.txt' = "Ok(Disconnected(InternalTunnelError))`r`n"
  'date.txt' = "Thu, 10 Dec 2026 09:08:30 +0000`r`n"
  'daemon.log' = ($d -join "`r`n") + "`r`n"
}
New-Zip (Join-Path $Out 'windrop.zip') $wd

# ---------------- macOS: healthy, with system-log noise that must NOT be reported (made-up values) ----------------
# Other apps crashing or being refused in launchd/install logs, the captive-portal probe meeting TLS inspection,
# a UDP source-port clash, the app's connectivity verifier being refused, and install.log's two-digit timezone.
$b = [datetime]::SpecifyKind([datetime]'2026-12-10T08:00:00', 'Utc')
$d = New-Object Collections.Generic.List[string]
$d.Add((L $b 'INFO' 'warp::warp_service' 'Starting WarpService pid=411 run_id=m'))
$d.Add((L $b.AddMilliseconds(1) 'INFO' 'warp::warp_service' 'Version: 2026.9.4083.0'))
for ($m = 1; $m -lt 60; $m += 5) { $d.Add((L $b.AddMinutes($m) 'DEBUG' 'actor_connection::handler' 'Connection healthy')) }
$d.Add((L $b.AddMinutes(10) 'WARN' 'warp_edge::socket::udp' 'Failed to bind to preferred UDP socket err=Os { code: 48, kind: AddrInUse, message: "Address already in use" } preferred_addr=192.0.2.20:50564'))
$d.Add((L $b.AddMinutes(12) 'WARN' 'captive_portal::detections::transport' 'HTTPS test request failed error=Tls(Custom { kind: InvalidData, error: InvalidCertificate(UnknownIssuer) }) host="cloudflarecp.com"'))
# DEX traceroutes refused raw sockets, a benign registration-load warning at start-up (2026-12-11 sample)
for ($k = 0; $k -lt 5; $k++) { $d.Add((L $b.AddMinutes(30 + $k) 'ERROR' 'dex' 'Failed to run eyeball-to-edge traceroute err=Failed to probe hop. Operation not permitted (os error 1) peer_string="192.0.2.6"')) }
$d.Add((L $b.AddSeconds(1) 'WARN' 'actor_configuration::handler::init' 'Failed to load Registration error=Io(Os { code: 2, kind: NotFound, message: "No such file or directory" })'))
$dex = (0..9 | ForEach-Object { L $b.AddMinutes(40 + $_) 'WARN' 'dex' 'Collect HTTP test failed err=TLS handshake failed: invalid peer certificate: UnknownIssuer' }) -join "`n"
# another vendor's extension waiting for approval; Cloudflare's own is enabled
$sext = @(
  '2 extension(s)'
  '    Identifier:         com.example.vpn.network-extension'
  '    State:              activated waiting for user'
  '    Identifier:         com.cloudflare.1dot1dot1dot1.macos.warp.daemon'
  '    State:              activated enabled'
) -join "`n"
$xpc = @(
  (L $b.AddMinutes(20) 'INFO' 'xpc' '(system/com.example.helper [8123]) <Notice>: exited due to SIGSEGV | sent by exc handler[8123], ran for 1000ms')
  (L $b.AddMinutes(21) 'INFO' 'xpc' '(gui/501 [9001]) <Warning>: failed activation: name = com.example.agent, error = 1: Operation not permitted')
  # a user's own keep-alive script with "warp" in its launchd label (2026-12-14 sample): not the client crashing
  (L $b.AddMinutes(22) 'INFO' 'xpc' '(gui/501/com.example.warp-keepalive [9101]) <Notice>: exited due to exit(1), ran for 36908ms')
  (L $b.AddMinutes(52) 'INFO' 'xpc' '(gui/501/com.example.warp-keepalive [9188]) <Notice>: exited due to exit(1), ran for 37534ms')
) -join "`n"
$inst = @(
  '2026-12-04 11:38:54+01 mac-test2 installd[700]: PackageKit: ----- Begin install -----'
  '2026-12-04 11:38:55+01 mac-test2 installd[700]: PackageKit: Installed "Cloudflare WARP" (2026.9.4083.0)'
  '2026-12-04 11:39:00+01 mac-test2 softwareupdated[705]: example: Too many open files in some other process'
) -join "`n"
$mg = @(
  '[2026-12-10T08:05:00.000Z][INFO][2700] VersionInfo: version=2026.9.4083.0'
  '[2026-12-10T08:06:00.000Z][ERROR][2700] Connectivity verifier: socket error: SocketException: Connection refused (OS Error: Connection refused, errno = 61), address = help.example.com, port = 63672'
) -join "`n"
$mn = @{
  'platform.txt' = "macOS`n"
  'version.txt' = "Version: 2026.9.4083.0`n"
  'warp-status.txt' = "Ok(Connected { network_health: NetworkHealthy })`n"
  'date.txt' = "Thu, 10 Dec 2026 09:00:00 +0000`n"
  'daemon.log' = ($d -join "`n") + "`n"
  'xpc-launchd.log' = $xpc + "`n"
  'macos_install.log' = $inst + "`n"
  'gui-log-testuser.log' = (@($mg) * 6 -join "`n") + "`n"
  'dex.log' = $dex + "`n"
  'system-extension-diagnostics.txt' = $sext + "`n"
  'sysinfo.json' = '{"uptime": 86400, "distribution_id": "macos", "kernel_version": "24.2.0", "host_name": "mac-test2.local"}'
}
New-Zip (Join-Path $Out 'macnoise.zip') $mn

# ---------------- Windows shared desk: healthy, with noise from the 2026-12-11 sample (made-up values) ----------------
# A reboot (Windows logs presence/screen lines just before "Starting WarpService"), DNS checks failing during sleep
# and wake a day earlier, outside-tunnel probes meeting a captive portal's certificate, and months-old app logs
# from another user on the previous version. None of it is a fault.
$b = [datetime]::SpecifyKind([datetime]'2026-12-09T08:00:00', 'Utc')
$d = New-Object Collections.Generic.List[string]
$d.Add((L $b 'INFO' 'warp::warp_service' 'Starting WarpService pid=5001 run_id=s1'))
$d.Add((L $b.AddMilliseconds(1) 'INFO' 'warp::warp_service' 'Version: 2026.9.4083.0'))
for ($m = 1; $m -lt 600; $m += 7) { $d.Add((L $b.AddMinutes($m) 'DEBUG' 'actor_connection::handler' 'Connection healthy')) }
# One burst of 401s hours before the diag, after which the client carried on: info only (2026-12-16 sample).
$d.Add((L $b.AddMinutes(90) 'WARN' 'actor_notification::connection' 'Failed to connect to notification service (reg_id=t.00000000-0000-4000-8000-000000000011): HTTP error: 401 Unauthorized trace_log_count=0'))
for ($k = 0; $k -lt 12; $k++) { $d.Add((L $b.AddMinutes(60 + 20 * $k) 'ERROR' 'connectivity_check' 'DNS connectivity check failed to resolve host="connectivity-check.warp-svc."')) }
for ($k = 0; $k -lt 6; $k++) {
  $t = $b.AddMinutes(300 + $k)
  $d.Add((L $t 'ERROR' 'rustls_platform_verifier::verification::windows' 'failed to verify TLS certificate: invalid peer certificate: UnknownIssuer'))
  $d.Add((L $t.AddMilliseconds(1) 'WARN' 'connectivity_check' 'Outside-tunnel latency probe TLS handshake failed endpoint=192.0.2.3:443 err=Custom { kind: InvalidData, error: InvalidCertificate(UnknownIssuer) }'))
}
# The service panics while it is stopping for the reboot (logged as classification=Shutdown(...)): not a crash users see.
$s0 = $b.AddMinutes(600)
$d.Add((L $s0 'DEBUG' 'warp_connection::controller' 'Stopping WarpConnection state=Disconnected'))
$d.Add((L $s0.AddMilliseconds(20) 'ERROR' 'no-filter' ('panicked at network-info\src\win\power_notifier.rs:37:13 panic.file="network-info\\src\\win\\power_notifier.rs" panic.line=37 panic.column=13 backtrace=   0: <unknown>' + "`r`n      1: <unknown>`r`n    classification=Shutdown(PowerNotifier)")))
$r = $b.AddMinutes(600).AddSeconds(95)   # machine restarted: 95 s of silence, no stop logged
$d.Add((L $r 'INFO' 'warp_svc::windows' 'Starting warp service with arguments: ["CloudflareWARP"]'))
$d.Add((L $r.AddMilliseconds(2) 'INFO' 'warp_svc::windows' 'Console display state changed state=On'))
$d.Add((L $r.AddMilliseconds(3) 'INFO' 'warp_svc::windows' 'Global user presence changed status=Present'))
$d.Add((L $r.AddMilliseconds(90) 'INFO' 'warp::warp_service' 'Starting WarpService pid=5002 run_id=s2'))
$d.Add((L $r.AddMilliseconds(91) 'INFO' 'warp::warp_service' 'Version: 2026.9.4083.0'))
for ($m = 1; $m -lt 120; $m += 7) { $d.Add((L $r.AddMinutes($m) 'DEBUG' 'actor_connection::handler' 'Connection healthy')) }
# The user reset the registration from the app and re-enrolled: the server-side delete returns 404 "Registration
# not found" (from the 2026-12-15 sample). That is cleanup after a user action, not a revoked device.
$t = $r.AddMinutes(121)
$d.Add((L $t 'DEBUG' 'actor_ipc::dispatch' 'Ipc request: 00000000-0000-4000-8000-000000000001; DeleteRegistration'))
$d.Add((L $t.AddSeconds(2) 'ERROR' 'api_request{request_id=00000000-0000-4000-8000-000000000002 request=delete_registration}: warp_api_client::client::wdapi' 'Failed API Request endpoint=DeleteRegistrationRequest(DeleteRegistrationEndpoint { registration_id: Teams("00000000-0000-4000-8000-000000000003") }) err=ApiFailure { code: 404, message: "Registration not found" }'))
$d.Add((L $t.AddSeconds(2) 'DEBUG' 'api_request{request_id=00000000-0000-4000-8000-000000000002 request=delete_registration}: warp_api_client::errors' 'API error code requires daemon action=DeleteRegistration status_code=404 error_message=WarpApiErrorMessage { code: 1006, message: Some("Registration not found") } url=None'))
for ($m = 123; $m -lt 160; $m += 7) { $d.Add((L $r.AddMinutes($m) 'DEBUG' 'actor_connection::handler' 'Connection healthy')) }
# connectivity.txt builder: every inside-tunnel trace timed out; the outside-tunnel trace either worked or timed out too.
$connTO = { param([bool]$outsideOk)
  $to = { param($h, $via) "Error Tracing '$h' via ${via}:`r`nreqwest::Error { kind: Request, url: `"https://$h/cdn-cgi/trace`", source: TimedOut }`r`n`r`n" }
  "`r`n====================================================================`r`nTunnel Endpoint`r`n====================================================================`r`n`r`n162.159.193.5`r`n`r`n" +
  "====================================================================`r`nTrace Result`r`n====================================================================`r`n`r`nInside Tunnel`r`n-------------`r`n`r`n" +
  (& $to 'connectivity.cloudflareclient.com' '162.159.137.65') + (& $to 'connectivity.cloudflareclient.com' '162.159.138.65') +
  "Outside Tunnel`r`n--------------`r`n`r`n" +
  (& $trace '162.159.193.5' $false 'Os { code: 10013, kind: PermissionDenied, message: "An attempt was made to access a socket in a way forbidden by its access permissions." }') +
  $(if ($outsideOk) { & $trace '162.159.192.1' $true '' } else { & $to 'engage.cloudflareclient.com' '162.159.192.1' }) }
$ws = @{
  'platform.txt' = "windows`r`n"
  'version.txt' = "Version: 2026.9.4083.0`r`n"
  'warp-status.txt' = "Ok(Connected { network_health: NetworkHealthy })`r`n"
  'date.txt' = "Wed, 09 Dec 2026 20:00:00 +0000`r`n"
  'daemon.log' = ($d -join "`r`n") + "`r`n"
  'gui-log-olduser.log' = "[2026-07-24T11:07:51.000Z][INFO][3100] VersionInfo: version=2026.6.880.0`r`n[2026-07-24T11:07:52.000Z][INFO][3100] Window visibility changed`r`n"
  # The 2026.9 Windows app dumps its state with "ipcError: null" (not an IPC error) and shows its window at each
  # connect stage: no daemon errors, so info only (2026-12-17 sample).
  'gui-log-testuser.log' = "[2026-12-09T18:00:00.000Z][INFO][3200] VersionInfo: version=2026.9.4083.0`r`n" +
    ((0..7 | ForEach-Object { "[2026-12-09T18:00:0$_.000Z][INFO][3200] (Memory: 100 bytes) onChange(UIStatusMessageCubit, Change { currentState: UIStatusMessageState.initialized(isTeams: true, ipcError: null) })" }) -join "`r`n") + "`r`n" +
    ((10..21 | ForEach-Object { "[2026-12-09T18:01:$_.000Z][INFO][3200] (Memory: 100 bytes) showWindow: START - lifecycle=null, forceToFront=false" }) -join "`r`n") + "`r`n" +
    # Also not daemon failures: another user's app status ignored, and the daemon answering "no registration".
    ((30..35 | ForEach-Object { "[2026-12-09T18:01:$_.000Z][INFO][3200] Ignoring status update meant for other GUI instance tag: IpcError |Warp.UI.IPC.Connection.WarpConnection|" }) -join "`r`n") + "`r`n" +
    ((40..45 | ForEach-Object { "[2026-12-09T18:01:$_.000Z][ERROR][3200] (Memory: 100 bytes) Cache<ClientAppSettings> fetch error: IpcError.unexpectedStatus(field0: IpcStatus.missingRegistration())" }) -join "`r`n") + "`r`n"
  # One brief main-loop stall in the last day: common on healthy devices, info only (2026-12-15 sample).
  'taskdump.log' = (L $r.AddMinutes(100) 'DEBUG' 'task-dump' 'Dumping task state source="main-loop-watchdog" missed_ticks=5') + "`r`n"
  # warp-diag's checks timed out inside AND outside the tunnel: the device or warp-diag was stuck, not the tunnel.
  # Info only (13 of 14 such devices in the 2026-12-16 sample).
  'connectivity.txt' = (& $connTO $false)
}
New-Zip (Join-Path $Out 'winshared.zip') $ws

# ---------------- Windows: daemon crash from a Windows Filtering Platform commit failure (made-up values) ----------------
$b = [datetime]::SpecifyKind([datetime]'2026-12-10T07:00:00', 'Utc')
$d = New-Object Collections.Generic.List[string]
$d.Add((L $b 'INFO' 'warp::warp_service' 'Starting WarpService pid=7001 run_id=p'))
$d.Add((L $b.AddMilliseconds(1) 'INFO' 'warp::warp_service' 'Version: 2026.9.4083.0'))
$t = $b.AddMinutes(30)
$d.Add((L $t 'ERROR' 'no-filter' "panicked at warp-connection\src\tunnel\mod.rs:711:14:"))
$d.Add('Firewall engine should be responding: ApplyError(TransactionFailure(FailedToCommit)) panic.file="warp-connection\\src\\tunnel\\mod.rs"')
$d.Add((L $t 'ERROR' 'no-filter' "panicked at warp\src\warp_service.rs:287:25:"))
$d.Add('Actor [connection] panicked unexpectedly: task 55 panicked with message "Firewall engine should be responding"')
$d.Add((L $t.AddMilliseconds(5) 'ERROR' 'no-filter' "panicked at warp\src\warp_service.rs:360:21:"))
$d.Add('Critical task unexpectedly stopped')
$d.Add((L $t.AddSeconds(4) 'INFO' 'warp::warp_service' 'Starting WarpService pid=7002 run_id=q'))
$d.Add((L $t.AddSeconds(4).AddMilliseconds(1) 'INFO' 'warp::warp_service' 'Version: 2026.9.4083.0'))
# The app reconnects to the restarted service with a one-second burst that trips the in-flight quota:
# catching up after a start, so ipc-storm is info, not critical (2026-12-16 sample).
$q = $t.AddSeconds(10)
for ($k = 0; $k -lt 120; $k++) { $d.Add((L $q.AddMilliseconds(5 * $k) 'DEBUG' 'actor_ipc::dispatch' ('Ipc request: 00000000-0000-4000-9000-{0:D12}; {1}' -f $k, @('GetMDMConfigurations', 'GetAppSettings')[$k % 2]))) }
for ($k = 0; $k -lt 40; $k++) { $d.Add((L $q.AddMilliseconds(5 * $k + 2) 'WARN' 'actor_ipc::handler' ('IPC client exceeded in-flight request quota; rejecting request id=00000000-0000-4000-a000-{0:D12} request_type=GetAppSettings quota=32' -f $k))) }
$wp = @{
  'platform.txt' = "windows`r`n"
  'version.txt' = "2026.9.4083.0`r`n"
  'warp-status.txt' = "Ok(Connected { network_health: NetworkHealthy })`r`n"
  'date.txt' = "Thu, 10 Dec 2026 08:00:00 +0000`r`n"
  'daemon.log' = ($d -join "`r`n") + "`r`n"
  # Three stalls around the crash: a warning.
  'taskdump.log' = ((0..2 | ForEach-Object { L $t.AddSeconds(-20 + 5 * $_) 'DEBUG' 'task-dump' ('Dumping task state source="main-loop-watchdog" missed_ticks={0}' -f (5 * ($_ + 1))) }) -join "`r`n") + "`r`n"
  'warp-diag-log.txt' = "2026-12-10T08:00:01.000Z DEBUG hickory_net::udp::udp_stream: unable to bind port, attempt: 0: An attempt was made to access a socket in a way forbidden by its access permissions. (os error 10013)`r`n"
  # Inside-tunnel traces timed out while the outside one worked: a real tunnel problem (conn-in warning).
  'connectivity.txt' = (& $connTO $true)
}
New-Zip (Join-Path $Out 'winpanic.zip') $wp

# ---------------- Windows: degraded network, DNS settings that won't apply, a drifting clock, an old build (made-up values) ----------------
# From the 2026-12-13 sample. Expected: degraded, dnsset, diagipc and oldver warnings, clock as a warning (90 s),
# and wintun: the tunnel adapter failed to set up 3 times (2026-12-14 sample).
$b = [datetime]::SpecifyKind([datetime]'2026-12-12T08:00:00', 'Utc')
$d = New-Object Collections.Generic.List[string]
$d.Add((L $b 'INFO' 'warp::warp_service' 'Starting WarpService pid=8001 run_id=d'))
$d.Add((L $b.AddMilliseconds(1) 'INFO' 'warp::warp_service' 'Version: 2025.10.186.0'))
for ($m = 1; $m -lt 600; $m += 7) { $d.Add((L $b.AddMinutes($m) 'DEBUG' 'actor_connection::handler' 'Connection healthy')) }
for ($k = 0; $k -lt 4; $k++) {
  $t = $b.AddMinutes(100 + 30 * $k)
  $d.Add((L $t 'DEBUG' 'warp_connection::dns::dns_recovery::windows' 'Applying DNS settings ADVERTISED_DNS_TARGETS=[127.0.2.2, 127.0.2.3] v4_ifaces=[] v6_ifaces=[]'))
  $d.Add((L $t.AddMilliseconds(1) 'ERROR' 'warp_connection::dns::dns_recovery::windows' 'Error setting DNS servers Custom { kind: Other, error: "No DNS settings applied" }'))
  $d.Add((L $t.AddMilliseconds(2) 'DEBUG' 'warp_connection::connection' 'WARP connection startup failed error=FailedToSetDns(FailedToSetDns)'))
}
for ($k = 0; $k -lt 3; $k++) {
  $t = $b.AddMinutes(250 + 20 * $k)
  $d.Add((L $t 'ERROR' 'wintun' 'Timed out waiting for device query: The wait operation timed out. (Code 0x00000102)'))
  $d.Add((L $t.AddMilliseconds(5) 'ERROR' 'wintun' 'Failed to setup adapter (problem code: 0x1, ntstatus: 0xC0000467): The process cannot access the file because it is being used by another process. (Code 0x00000020)'))
  $d.Add((L $t.AddMilliseconds(9) 'DEBUG' 'warp_connection::connection' 'WARP connection startup failed error=IoError(AnnotatedIoError)'))
}
$d.Add((L $b.AddMinutes(200) 'WARN' 'cf_ntp_client::clock' 'System clock differs significantly from NTP time ntp_server="time.example.com" offset_seconds=12.5 ntp_server_is_ahead=false'))
$d.Add((L $b.AddMinutes(400) 'WARN' 'cf_ntp_client::clock' 'System clock differs significantly from NTP time ntp_server="time.example.com" offset_seconds=90.25 ntp_server_is_ahead=false'))
# A 401 ten minutes before the diag: still a warning (auth).
$d.Add((L $b.AddMinutes(590) 'WARN' 'actor_notification::connection' 'Failed to connect to notification service (reg_id=t.00000000-0000-4000-8000-000000000010): HTTP error: 401 Unauthorized trace_log_count=0'))
$wd = @{
  'platform.txt' = "windows`r`n"
  'version.txt' = "Version: 2025.10.186.0`r`n"
  'warp-status.txt' = "Ok(Connected { network_health: NetworkDegraded { loss_percent: 6.25, rtt_ms: 420 }, edge_connection_source_ip: Some(192.0.2.20) })`r`n"
  'daemon_info_collection_error.txt' = "The IPC call hit a timeout and could not be processed`r`n"
  'date.txt' = "Sat, 12 Dec 2026 18:00:00 +0000`r`n"
  'daemon.log' = ($d -join "`r`n") + "`r`n"
}
New-Zip (Join-Path $Out 'winstatus.zip') $wd

# ---------------- Linux: paused when collected, empty fallback list, nothing else wrong (made-up values) ----------------
# From the 2026-12-14 sample. Expected: manualoff warning (paused) and fb as info only.
$b = [datetime]::SpecifyKind([datetime]'2026-12-13T08:00:00', 'Utc')
$d = New-Object Collections.Generic.List[string]
$d.Add((L $b 'INFO' 'warp::warp_service' 'Starting WarpService pid=9001 run_id=l'))
$d.Add((L $b.AddMilliseconds(1) 'INFO' 'warp::warp_service' 'Version: 2026.9.3927.0'))
for ($m = 1; $m -lt 600; $m += 7) { $d.Add((L $b.AddMinutes($m) 'DEBUG' 'actor_connection::handler' 'Connection healthy')) }
$lp = @{
  'platform.txt' = "linux`n"
  'version.txt' = "Version: 2026.9.3927.0`n"
  'warp-status.txt' = "Ok(Disconnected(Paused))`n"
  'warp-dns-fallbacks.txt' = ""
  'date.txt' = "Sun Dec 13 18:00:00 UTC 2026`n"
  'daemon.log' = ($d -join "`n") + "`n"
}
New-Zip (Join-Path $Out 'linpaused.zip') $lp
Get-ChildItem $Out -Filter *.zip | Select-Object Name, Length
