# WARP diag explorer

A browser-only analyser for Cloudflare WARP / Cloudflare One Client diag zips from Linux, Windows and macOS. Drop a `warp-diag` zip on the page to get:

- a plain-English headline and findings, ranked critical → info
- a per-minute chart of the daemon logs, with problem windows shaded
- merged, filterable logs, a file browser and device facts
- a Markdown summary you can copy, and a plain-text email for Cloudflare Support with personal details masked

It was built after Cloudflare's dashboard diagnostic reported "no issues" on a diag where a stale GUI, left running after a package upgrade, was flooding the daemon with IPC requests.

## What it detects

Each finding says what went wrong and when, quotes the log lines behind it (click one to open it in the logs), and lists what to check next. The rules were tuned on about 3,900 real diags from a large Windows, macOS and Linux fleet, so benign noise stays quiet.

**Tunnel and connectivity**

| Finding | What it means |
|---|---|
| `tunloop` | Windows: the tunnel adapter is stopped seconds after connecting, over and over (`TunDriverStopped`). Critical from 30 cycles in one hour |
| `tundrop` | The tunnel connection fails within a minute of connecting, over and over, for a reason other than the adapter stopping. Seen on macOS as `SocketSend`/`AddrNotAvailable` on WireGuard and `BrokenPipe` on MASQUE |
| `conn-in` | Every HTTPS check through the tunnel timed out while the client said it was Connected. If warp-diag's outside-tunnel check timed out too, the device or warp-diag was stuck, not the tunnel: that is info |
| `conn` | warp-diag's own connectivity checks failed, including the outside-tunnel check that catches TLS interception. Failures caused by warp-diag running out of files are left out |
| `status` | The client wasn't connected when the diag was taken, naming any tunnel drops in the 30 minutes before it (a few TunDriverStopped drops is the tunnel loop starting) |
| `degraded` | Connected, but the client itself rated the network as degraded (`NetworkDegraded`), with the packet loss and round trip it measured |
| `manualoff` | The client had been switched off or paused by hand (`Disconnected(Manual)` or `Disconnected(Paused)`). A warning, since it's a choice rather than a fault |
| `svcdown` | The WARP service wasn't running: warp-diag couldn't reach it and the daemon log stops before collection |
| `statusipc` | warp-diag couldn't get the state over IPC, but the daemon log runs up to collection, so the state is unknown rather than "not connected". Seen with remote captures |
| `flap` | The tunnel reconnected many times in one hour |
| `dnsset` | The connection failed to start 3 or more times because DNS settings couldn't be applied (`FailedToSetDns`, usually with no adapters listed) |
| `wintun` | Windows: the wintun tunnel adapter couldn't be created 3 or more times, typically "being used by another process" (ntstatus `0xC0000467`), often with `IoError` startup failures. One failure that the next attempt recovers from is normal and stays quiet |
| `he` | Repeated failed connectivity checks to the Cloudflare edge |
| `quality` | Tunnel packet loss or high latency (95th percentile RTT) |
| `routes` | The default route kept changing, up to hundreds of times an hour |
| `fw10013` | Windows error 10013: local socket permissions blocked the tunnel |
| `cert` | TLS certificate errors talking to Cloudflare |
| `cp` | A captive portal was detected |

**DNS**

| Finding | What it means |
|---|---|
| `dnscheck` | The DNS connectivity check failed |
| `dnsto` | A high share of DNS queries timed out |
| `doh` | DNS-over-HTTPS requests to Cloudflare failed |
| `port53` | Another program holds port 53 |
| `fb` | `warp-dns-fallbacks.txt` is empty, so local-domain fallback queries had nowhere to go. A warning only when DNS is also failing; otherwise info, as it's often momentary |
| `resolv` | `resolv.conf` has characters the client can't parse |

**Client service and app**

| Finding | What it means |
|---|---|
| `panic` | A WARP process crashed. Lists the crash reasons (most often the watchdog killing an unresponsive connection actor) and whether it was recent |
| `shutpanic` | Info only: the service panicked while it was already stopping (`classification=Shutdown(...)`, or within 5 s of a shutdown). Not counted as a crash. Out-of-memory, paging-file and hang panics still count as crashes |
| `restarts` | The service started more than once. A warning only when a start followed a crash rather than a clean stop |
| `watchdog` | The daemon's main loop stalled 3 or more times in the day before the logs. One or two brief stalls are common on healthy devices and are info only |
| `fd` | The daemon ran out of file descriptors or sockets |
| `stale-gui` | The app kept running from an old build that an upgrade had deleted |
| `ipc-storm` | The app flooded the daemon with IPC requests. Short bursts when the app starts, and bursts that all fall within 2 minutes of a service start (the app reconnecting after a boot or crash), are info |
| `gui-ipc`, `gui-many`, `gui-old` | The app kept failing to talk to the daemon, per signed-in user; older errors only are info. Lines where the daemon did answer (an error status, another user's message, `ipcError: null` state dumps) don't count, and window pop-ups with no errors are info |
| `gui-ver` | The app and the daemon report different versions |
| `churn` | The daemon logs only cover a short span; anything earlier was overwritten |

**Device, install and policy**

| Finding | What it means |
|---|---|
| `install` | An install or upgrade failed. Names the failing installer action (for example `CleanupServicingTokenCA`, error 1603) from the UTF-16 MSI logs and quotes the failure lines. Info if a later upgrade succeeded |
| `badver` | The installed client version was withdrawn by Cloudflare |
| `oldver` | The client is 6 or more months older than the diag (a warning from 12 months), judged from the year and month in its version |
| `clock` | The device clock was off Cloudflare's NTP time. Info below a minute, a warning from 60 seconds |
| `sw` | Other VPN or security software is installed. A warning only alongside connection problems |
| `revoked` | The device registration looks revoked or missing. A registration the user reset from the app (the server's 404 "Registration not found" on cleanup) doesn't count |
| `auth` | Registration or authentication errors. Info only when none fall in the 2 hours before the diag and the client is connected, since a single burst of 401s that clears on its own isn't a fault |
| `perm` | The daemon was refused permission |
| `ext` | The macOS network extension isn't approved or running |
| `dexperm` | DEX traceroute tests can't run on this device |
| `diagfd` | warp-diag itself ran out of file descriptors while collecting, so parts of the diag are missing. Usually thousands of old snapshot files |
| `diagipc` | The service timed out answering warp-diag during collection (`daemon_info_collection_error.txt`). Usually alongside the tunnel loop, a crash or a stall |
| `uptime`, `top` | Info: device uptime, and the most frequent warnings and errors |

## Privacy

Everything happens in the browser. The page makes no network requests apart from loading its fonts, and `public/_headers` sets `connect-src 'none'` so it can't send a diag anywhere. Never commit a real diag: `.gitignore` blocks `*.zip`.

## Many diags at once

The **Batch** tab analyses a whole folder of diag zips: one row per diag with its headline, critical and warning findings, client version and log span, sorted worst first. Click a row to open that diag in full, or export the table as CSV or Markdown. **Email Cloudflare Support** groups the findings across the fleet: each issue with its device count, client versions, platforms and error kinds, plus a question for Cloudflare. Issues on only a few devices go on one "Also seen" line. Hostnames, emails and user paths are masked. Dropping several zips anywhere also opens Batch.

To collect diags remotely, use `tools/Invoke-WarpDiagCapture.ps1`. It uses the Cloudflare DEX remote captures API to:

1. find each device by name or user email, and skip any that aren't eligible (client 2024.12.492.0 or later, Windows/macOS/Linux, Traffic and DNS or Traffic only mode, connected in the last hour)
2. with `-SkipCaptured`, leave out devices that already have a successful capture, so reruns don't spend quota on them
3. check the account's capture quota
4. start `warp-diag` captures, 10 devices per request (the API's limit)
5. poll until each finishes, then download every zip into a dated folder (default `~\warp-diags\`), plus a `manifest.csv`. A capture that finished but couldn't be downloaded is marked `NOT DOWNLOADED`; rerun with `-DownloadOnly` later to fetch it

```powershell
# List devices connected in the last hour that can take a capture (starts nothing)
./tools/Invoke-WarpDiagCapture.ps1 -AccountId <account-id> -ListEligible -Headers $headers | Format-Table

# Pick 10 random Windows ones into devices.txt, review it, then capture
./tools/Invoke-WarpDiagCapture.ps1 -AccountId <account-id> -ListEligible -Platform windows -Headers $headers |
    Get-Random -Count 10 | Select-Object -ExpandProperty deviceName | Set-Content .\devices.txt

# Or every eligible device that has no successful capture in the last 30 days (-CapturedSince to change)
./tools/Invoke-WarpDiagCapture.ps1 -AccountId <account-id> -ListEligible -SkipCaptured -Headers $headers |
    Select-Object -ExpandProperty deviceName | Set-Content .\devices.txt

# Preview what it would do
./tools/Invoke-WarpDiagCapture.ps1 -AccountId <account-id> -DeviceListPath .\devices.txt -WhatIf

# Run it (asks for confirmation before starting captures)
./tools/Invoke-WarpDiagCapture.ps1 -AccountId <account-id> -Device 'LAPTOP-1234','someone@example.com' -Headers $headers

# Download captures already started, e.g. from the dashboard
./tools/Invoke-WarpDiagCapture.ps1 -AccountId <account-id> -DownloadOnly -Since (Get-Date).AddDays(-1) -Headers $headers
```

**Auth:** pass `-Headers` (Global API Key or bearer token headers), `-ApiToken` (SecureString), or set `CLOUDFLARE_API_TOKEN`. Prefer an API token scoped to one account with only **Cloudflare DEX Write**. A Global API Key can do anything your user can, on every account; the script warns when one is used.

**Data handling:** each zip holds up to 96 hours of the user's client logs, including email, hostnames, network details and installed software. Get approval before collecting from other people's devices, keep the output on your work machine, and never commit it. Fill in the manifest's `known_cause` column when a ticket confirms what went wrong: those diags are the ones that improve the detectors.

## Layout

| Path | What it is |
|---|---|
| `public/index.html` | The whole app: one file, no dependencies |
| `public/_headers` | Security headers served by Workers static assets |
| `wrangler.jsonc` | Worker config (static assets only, no script) |
| `fixtures/make-fixtures.ps1` | Builds synthetic Windows and macOS diags in `fixtures/out/` |
| `tools/Invoke-WarpDiagCapture.ps1` | Starts remote warp-diag captures on many devices and downloads them |

## Run locally

```powershell
npx wrangler dev
```

To test with the synthetic diags:

```powershell
./fixtures/make-fixtures.ps1
```

## Deploy

Workers Builds deploys every push to `main` (build command empty, deploy command `npx wrangler deploy`). Don't run `wrangler deploy` by hand under a different `name`, or you'll get a second Worker.

The app is served only at `warp-diag-explorer.newcombe.dev`, which is set in `wrangler.jsonc`. That hostname is protected by a Cloudflare Access self-hosted app, which is managed in Zero Trust, not in this repo. `workers.dev` and preview URLs are switched off. If you add a hostname, protect it in Access before you deploy it.

## Licence

MIT. See [LICENSE](LICENSE).
