# WARP diag explorer

A browser-only analyser for Cloudflare WARP / Cloudflare One Client diag zips from Linux, Windows and macOS. Drop a `warp-diag` zip on the page to get:

- a plain-English headline and findings, ranked critical → info
- a per-minute chart of the daemon logs, with problem windows shaded
- merged, filterable logs, a file browser and device facts
- a Markdown summary you can copy

It was built after Cloudflare's dashboard diagnostic reported "no issues" on a diag where a stale GUI, left running after a package upgrade, was flooding the daemon with IPC requests.

## Privacy

Everything happens in the browser. The page makes no network requests apart from loading its fonts, and `public/_headers` sets `connect-src 'none'` so it can't send a diag anywhere. Never commit a real diag: `.gitignore` blocks `*.zip`.

## Many diags at once

The **Batch** tab analyses a whole folder of diag zips: one row per diag with its headline, critical and warning findings, client version and log span, sorted worst first. Click a row to open that diag in full, or export the table as CSV or Markdown. Dropping several zips anywhere also opens Batch.

To collect diags remotely, use `tools/Invoke-WarpDiagCapture.ps1`. It uses the Cloudflare DEX remote captures API to:

1. find each device by name or user email, and skip any that aren't eligible (client 2024.12.492.0 or later, Windows/macOS/Linux, Traffic and DNS or Traffic only mode, connected in the last hour)
2. with `-SkipCaptured`, leave out devices that already have a successful capture, so reruns don't spend quota on them
3. check the account's capture quota
4. start `warp-diag` captures, 10 devices per request (the API's limit)
5. poll until each finishes, then download every zip into a dated folder (default `~\warp-diags\`), plus a `manifest.csv`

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
