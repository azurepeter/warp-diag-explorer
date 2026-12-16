<#
.SYNOPSIS
  Starts remote warp-diag captures on many Cloudflare One Client devices, waits for them, and downloads the zips.

.DESCRIPTION
  Uses the Cloudflare DEX remote captures API:
    GET  /accounts/{id}/dex/commands/devices   find devices and check they are eligible
    GET  /accounts/{id}/dex/commands/quota     check the account's capture quota
    POST /accounts/{id}/dex/commands           start captures, at most 10 devices per request
    GET  /accounts/{id}/dex/commands           poll status (PENDING_EXEC, PENDING_UPLOAD, SUCCESS, FAILED)
    GET  /accounts/{id}/dex/commands/{cid}/downloads/{file}   download one zip

  Devices must run client 2024.12.492.0 or later on Windows, macOS or Linux, in Traffic and DNS or
  Traffic only mode, and must have been connected in the last hour.

  Each zip holds up to 96 hours of the user's client logs. Get approval before collecting from other
  people's devices, keep the output folder on your work machine, and never commit it.

  Output: one zip per device plus manifest.csv (device, user, status, file, and an empty known_cause
  column to fill in). Open the folder in the explorer's Batch tab to triage every diag at once.

.PARAMETER AccountId
  Cloudflare account ID.

.PARAMETER Device
  Device names or user emails. An email selects every eligible device that user has.

.PARAMETER DeviceListPath
  Text file with one device name or email per line. Blank lines and lines starting with # are ignored.

.PARAMETER Headers
  Auth headers you already use, e.g. @{ 'X-Auth-Email' = ...; 'X-Auth-Key' = ... } or
  @{ Authorization = 'Bearer ...' }. Without -Headers or -ApiToken, $env:CLOUDFLARE_API_TOKEN is used.

.PARAMETER ApiToken
  A scoped API token as a SecureString. Recommended: account-scoped, permission "Cloudflare DEX Write".

.PARAMETER TestAllRoutes
  Also run the client's "test all routes" check. Slower, and can slow the user's device while it runs.

.PARAMETER ListEligible
  Start nothing; return the devices connected in the last hour that can take a remote capture, as objects
  (deviceName, personEmail, platform, version, status, lastSeen, ...). Filter with -Platform, include the
  ones that can't with -IncludeIneligible, narrow with -Device <search text>. Scans up to -MaxDevices.

.PARAMETER Platform
  With -ListEligible: only devices whose platform contains this text, e.g. windows, mac, linux.

.PARAMETER SkipCaptured
  Leave out devices that already have a successful warp-diag capture since -CapturedSince, whoever
  started it (this script or the dashboard). Works with -ListEligible and when capturing, so a rerun
  doesn't spend quota on devices you already have. Matched by device ID from the capture history.

.PARAMETER CapturedSince
  With -SkipCaptured: how far back to look for earlier captures. Default: 30 days.

.PARAMETER DownloadOnly
  Start nothing; download successful warp-diag captures created since -Since (for example ones started
  from the dashboard). Filtered by -Device / -DeviceListPath when given.

.EXAMPLE
  # Pick 10 random Windows devices seen in the last hour, review the list, then capture them
  ./Invoke-WarpDiagCapture.ps1 -AccountId $production -ListEligible -Platform windows -Headers $headers |
      Get-Random -Count 10 | Select-Object -ExpandProperty deviceName | Set-Content .\devices.txt
  ./Invoke-WarpDiagCapture.ps1 -AccountId $production -DeviceListPath .\devices.txt -Headers $headers

.EXAMPLE
  # Every eligible device that hasn't been captured in the last 30 days
  ./Invoke-WarpDiagCapture.ps1 -AccountId $production -ListEligible -SkipCaptured -Headers $headers |
      Select-Object -ExpandProperty deviceName | Set-Content .\devices.txt

.EXAMPLE
  $ids ='alice@example.com','LAPTOP-1234'
  ./Invoke-WarpDiagCapture.ps1 -AccountId $production -Device $ids -Headers $headers

.EXAMPLE
  ./Invoke-WarpDiagCapture.ps1 -AccountId $production -DeviceListPath .\devices.txt -WhatIf

.EXAMPLE
  ./Invoke-WarpDiagCapture.ps1 -AccountId $production -DownloadOnly -Since (Get-Date).AddDays(-1) -Headers $headers
#>
[CmdletBinding(SupportsShouldProcess, ConfirmImpact = 'High')]
param(
    [Parameter(Mandatory)][string]$AccountId,
    [string[]]$Device,
    [string]$DeviceListPath,
    [string]$OutDir = (Join-Path $HOME ('warp-diags\' + (Get-Date -Format 'yyyy-MM-dd_HHmm'))),
    [hashtable]$Headers,
    [securestring]$ApiToken,
    [switch]$TestAllRoutes,
    [int]$PollSeconds = 30,
    [double]$TimeoutMinutes = 30,
    [switch]$DownloadOnly,
    [datetime]$Since = (Get-Date).AddDays(-1),
    [switch]$ListEligible,
    [string]$Platform,
    [switch]$IncludeIneligible,
    [int]$MaxDevices = 5000,
    [switch]$SkipCaptured,
    [datetime]$CapturedSince = (Get-Date).AddDays(-30)
)

$ErrorActionPreference = 'Stop'
$base = "https://api.cloudflare.com/client/v4/accounts/$AccountId/dex/commands"

# ---------- auth ----------
if (-not $Headers) {
    $tok = $null
    if ($ApiToken) { $tok = [System.Net.NetworkCredential]::new('', $ApiToken).Password }
    elseif ($env:CLOUDFLARE_API_TOKEN) { $tok = $env:CLOUDFLARE_API_TOKEN }
    if (-not $tok) { throw 'No credentials: pass -Headers, -ApiToken, or set $env:CLOUDFLARE_API_TOKEN.' }
    $Headers = @{ Authorization = "Bearer $tok" }
}
if ($Headers.ContainsKey('X-Auth-Key')) {
    Write-Warning 'Using a Global API Key. It can do anything your user can, on every account. A token scoped to "Cloudflare DEX Write" on one account is safer for this script.'
}

# ---------- API helpers ----------
function Invoke-Cf {
    param([string]$Method = 'GET', [string]$Path = '', [hashtable]$Query, $Body, [string]$OutFile, [string]$Uri)
    $uri = if ($Uri) { $Uri } else { $base + $Path }
    if ($Query) {
        $qs = ($Query.GetEnumerator() | Where-Object { $null -ne $_.Value -and '' -ne $_.Value } |
            ForEach-Object { [uri]::EscapeDataString($_.Key) + '=' + [uri]::EscapeDataString([string]$_.Value) }) -join '&'
        if ($qs) { $uri += '?' + $qs }
    }
    for ($try = 1; ; $try++) {
        try {
            if ($OutFile) {
                Invoke-WebRequest -Method Get -Uri $uri -Headers $Headers -OutFile $OutFile -UseBasicParsing | Out-Null
                return
            }
            $p = @{ Method = $Method; Uri = $uri; Headers = $Headers }
            if ($null -ne $Body) { $p.Body = ($Body | ConvertTo-Json -Depth 6); $p.ContentType = 'application/json' }
            $r = Invoke-RestMethod @p
            if ($r.PSObject.Properties.Name -contains 'success' -and -not $r.success) {
                throw ('Cloudflare API error: ' + (($r.errors | ForEach-Object { "$($_.code) $($_.message)" }) -join '; '))
            }
            return $r
        }
        catch {
            $code = 0
            if ($_.Exception.Response) { $code = [int]$_.Exception.Response.StatusCode }
            # Retry rate limits, server errors and dropped connections (no HTTP response at all).
            $net = $code -eq 0 -and ($_.Exception.GetType().Name -match 'HttpRequest|IOException|WebException|Aggregate|TaskCanceled|Socket')
            if (($code -eq 429 -or $code -ge 500 -or $net) -and $try -lt 4) {
                if ($OutFile) { Remove-Item -LiteralPath $OutFile -ErrorAction SilentlyContinue }
                Start-Sleep -Seconds (5 * $try); continue
            }
            throw
        }
    }
}

# The docs don't pin down whether list results are an array or wrapped ({devices:[..]} / {commands:[..]}), so accept both.
function Get-Items($r) {
    if ($null -eq $r.result) { return @() }
    if ($r.result -is [array]) { return $r.result }
    foreach ($k in 'devices', 'commands') { if ($r.result.PSObject.Properties.Name -contains $k) { return @($r.result.$k) } }
    return @($r.result)
}

function Get-Paged([string]$Path, [hashtable]$Query, [int]$Max = [int]::MaxValue) {
    $all = @(); $page = 1
    while ($all.Count -lt $Max) {
        $q = @{ page = $page; per_page = 50 }; if ($Query) { $Query.GetEnumerator() | ForEach-Object { $q[$_.Key] = $_.Value } }
        $r = Invoke-Cf -Path $Path -Query $q
        $items = @(Get-Items $r); $all += $items
        $tp = $r.result_info.total_pages
        if ($items.Count -lt 50 -or ($tp -and $page -ge $tp)) { break }
        $page++
    }
    return $all
}

function Get-Prop($o, [string[]]$names) {
    if ($null -eq $o) { return $null }
    foreach ($n in $names) { if ($o.PSObject.Properties.Name -contains $n -and $null -ne $o.$n -and '' -ne $o.$n) { return $o.$n } }
    return $null
}

# The devices endpoint returns one entry per registration, and a laptop can carry many old ones
# (device_not_connected) next to its live one. Keep one entry per device: the most recently seen
# eligible registration, or the most recent one if none is eligible. One capture per device also
# avoids Windows failing a second, concurrent capture.
function Select-BestRegistration($items) {
    @($items) | Where-Object { $_ } | Group-Object { Get-Prop $_ 'deviceId', 'deviceName' } | ForEach-Object {
        $_.Group | Sort-Object @{ Expression = { [bool](Get-Prop $_ 'eligible') }; Descending = $true }, @{ Expression = { [string](Get-Prop $_ 'timestamp') }; Descending = $true } | Select-Object -First 1
    }
}

# Device IDs (lower case) with a successful warp-diag capture since -CapturedSince, mapped to the latest
# capture date. Asked for a week at a time in case the API limits the from/to range.
function Get-CapturedIds {
    $ids = @{}
    $end = (Get-Date).ToUniversalTime().AddMinutes(1)
    $from = $CapturedSince.ToUniversalTime()
    while ($from -lt $end) {
        $to = $from.AddDays(7); if ($to -gt $end) { $to = $end }
        foreach ($c in @(Get-Paged '' @{ command_type = 'warp-diag'; status = 'SUCCESS'; from = $from.ToString('o'); to = $to.ToString('o') })) {
            if ((Get-Prop $c 'status') -and (Get-Prop $c 'status') -ne 'SUCCESS') { continue }
            $id = ([string](Get-Prop $c 'device_id')).ToLower(); if (-not $id) { continue }
            $d = [string](Get-Prop $c 'created_date')
            if (-not $ids.ContainsKey($id) -or $d -gt $ids[$id]) { $ids[$id] = $d }
        }
        $from = $to
    }
    Write-Host "$($ids.Count) device(s) already have a successful capture since $($CapturedSince.ToString('yyyy-MM-dd'))."
    return $ids
}

function Get-SafeName([string]$s) { if (-not $s) { return 'device' }; return ($s -replace '[^\w\.-]+', '_').Trim('_') }

# ---------- list mode: devices connected in the last hour ----------
if ($ListEligible) {
    $q = @{}; if ($Device) { $q.search = $Device[0] }
    $found = @(Get-Paged '/devices' $q $MaxDevices)
    if ($found.Count -gt $MaxDevices) {
        Write-Warning "More than $MaxDevices devices are connected; only the first $MaxDevices were scanned. Raise -MaxDevices to scan more."
        $found = @($found | Select-Object -First $MaxDevices)
    }
    $rows = Select-BestRegistration $found | Where-Object { $IncludeIneligible -or (Get-Prop $_ 'eligible') } |
        Where-Object { -not $Platform -or (Get-Prop $_ 'platform') -like "*$Platform*" } |
        ForEach-Object {
            [pscustomobject]@{
                deviceName       = Get-Prop $_ 'deviceName'
                personEmail      = Get-Prop $_ 'personEmail'
                platform         = Get-Prop $_ 'platform'
                version          = Get-Prop $_ 'version'
                status           = Get-Prop $_ 'status'
                lastSeen         = Get-Prop $_ 'timestamp'
                eligible         = [bool](Get-Prop $_ 'eligible')
                ineligibleReason = Get-Prop $_ 'ineligibleReason'
                deviceId         = Get-Prop $_ 'deviceId'
            }
        }
    $rows = @($rows)
    $skipped = ''
    if ($SkipCaptured -and $rows.Count) {
        $cap = Get-CapturedIds
        $before = $rows.Count
        $rows = @($rows | Where-Object { -not $cap.ContainsKey(([string]$_.deviceId).ToLower()) })
        $skipped = "; left out $($before - $rows.Count) already captured"
    }
    Write-Host "$($rows.Count) device(s) connected in the last hour$(if ($Platform) { " on '$Platform'" })$(if (-not $IncludeIneligible) { ', eligible for remote capture' }) (scanned $($found.Count)$skipped)."
    return $rows
}

# ---------- inputs ----------
$terms = @()
if ($Device) { $terms += $Device }
if ($DeviceListPath) { $terms += Get-Content -LiteralPath $DeviceListPath | ForEach-Object { $_.Trim() } | Where-Object { $_ -and -not $_.StartsWith('#') } }
$terms = @($terms | Select-Object -Unique)
if (-not $DownloadOnly -and -not $terms) { throw 'Give -Device or -DeviceListPath (or use -DownloadOnly).' }

New-Item -ItemType Directory -Force -Path $OutDir | Out-Null
$manifest = [System.Collections.Generic.List[object]]::new()
function Add-Row($term, $dev, $cmdId, $status, $file, $note) {
    $manifest.Add([pscustomobject]@{
            search_term    = $term
            device_name    = Get-Prop $dev 'deviceName', 'device_name'
            user_email     = Get-Prop $dev 'personEmail', 'user_email'
            platform       = Get-Prop $dev 'platform'
            client_version = Get-Prop $dev 'version'
            device_id      = Get-Prop $dev 'deviceId', 'device_id'
            command_id     = $cmdId
            status         = $status
            file           = $file
            note           = $note
            known_cause    = ''
        })
}

function Save-Capture($cmd, $dev) {
    $id = Get-Prop $cmd 'id'
    $fname = [string](Get-Prop $cmd 'filename')
    $label = Get-SafeName (Get-Prop $dev 'deviceName', 'device_name', 'user_email', 'personEmail', 'deviceId', 'device_id')
    $stamp = ''
    $cd = Get-Prop $cmd 'created_date'
    if ($cd) { $stamp = '_' + ([datetime]$cd).ToUniversalTime().ToString('yyyyMMdd-HHmm') }
    $path = Join-Path $OutDir ("{0}{1}_{2}.zip" -f $label, $stamp, $id.Substring(0, [Math]::Min(8, $id.Length)))
    if (Test-Path -LiteralPath $path) { return $path }

    # In practice the list's "filename" is a full URL on a device-scoped endpoint:
    #   https://api.cloudflare.com/client/v4/accounts/{acct}/dex/devices/{device}/commands/downloads/{file}.zip
    # Download from it directly, but only if it is this account on api.cloudflare.com, so the
    # credentials never go anywhere else. Otherwise fall back to the documented
    # /dex/commands/{id}/downloads/{filename} with a few spellings of the name.
    $cands = [System.Collections.Generic.List[string]]::new()
    $leafOf = $fname
    if ($fname -match '^https?://') {
        $u = [uri]$fname
        if ($u.Scheme -eq 'https' -and $u.Host -eq 'api.cloudflare.com' -and $u.AbsolutePath.StartsWith("/client/v4/accounts/$AccountId/dex/")) { $cands.Add($u.AbsoluteUri) }
        else { Write-Warning "Ignoring download URL outside this account on api.cloudflare.com: $($u.Host)$($u.AbsolutePath)" }
        $leafOf = ($u.AbsolutePath -split '/')[-1]
    }
    $seg = { param($s) (($s -split '/') | ForEach-Object { [uri]::EscapeDataString($_) }) -join '/' }
    foreach ($n in @($leafOf, ($leafOf -split '/')[-1])) {
        if (-not $n) { continue }
        $cands.Add($base + "/$id/downloads/" + (& $seg $n))
        if ($n -notmatch '\.zip$') { $cands.Add($base + "/$id/downloads/" + (& $seg ($n + '.zip'))) }
    }
    $cands.Add($base + "/$id/downloads/" + [uri]::EscapeDataString("$id.zip"))
    $tried = @()
    foreach ($c in ($cands | Select-Object -Unique)) {
        try {
            Invoke-Cf -Uri $c -OutFile $path
            if ((Get-Item -LiteralPath $path).Length -gt 0) { return $path }
            Remove-Item -LiteralPath $path -ErrorAction SilentlyContinue; $tried += "$c (empty)"
        }
        catch {
            Remove-Item -LiteralPath $path -ErrorAction SilentlyContinue
            $code = 0; if ($_.Exception.Response) { $code = [int]$_.Exception.Response.StatusCode }
            if ($code -ne 404 -and $code -ne 400) { throw }
            $tried += "$c ($code)"
        }
    }
    throw "no download name worked; API filename='$fname'; tried: $($tried -join ', ')"
}

try {
    # ---------- download-only mode ----------
    if ($DownloadOnly) {
        $cmds = Get-Paged '' @{ command_type = 'warp-diag'; status = 'SUCCESS'; from = $Since.ToUniversalTime().ToString('o'); to = (Get-Date).ToUniversalTime().ToString('o') }
        $total = $cmds.Count
        # Capture records carry device_id and user_email but no device name, so resolve names to device IDs.
        $names = @{}
        if ($terms) {
            $keep = @{}
            foreach ($t in $terms) {
                $keep[$t.ToLower()] = $t
                if ($t -notmatch '@') {
                    foreach ($d in @(Get-Paged '/devices' @{ search = $t })) {
                        if ((Get-Prop $d 'deviceName') -ieq $t) { $id = [string](Get-Prop $d 'deviceId'); $keep[$id.ToLower()] = $t; $names[$id] = Get-Prop $d 'deviceName' }
                    }
                }
            }
            $cmds = @($cmds | Where-Object { $keep.ContainsKey(([string](Get-Prop $_ 'user_email')).ToLower()) -or $keep.ContainsKey(([string](Get-Prop $_ 'device_id')).ToLower()) })
        }
        Write-Host "$total successful warp-diag capture(s) since $($Since.ToString('u'))$(if ($terms) { "; $($cmds.Count) match the $($terms.Count) device(s)/user(s) given" })."
        foreach ($c in $cmds) {
            $dev = [pscustomobject]@{ deviceName = $names[[string]$c.device_id]; device_id = $c.device_id; user_email = $c.user_email }
            $term = if ($dev.deviceName) { $dev.deviceName } else { '' }
            try { $p = Save-Capture $c $dev; Add-Row $term $dev $c.id 'SUCCESS' (Split-Path $p -Leaf) 'downloaded' }
            catch { Add-Row $term $dev $c.id 'NOT DOWNLOADED' '' ("capture finished but the download failed; rerun with -DownloadOnly later: " + $_.Exception.Message) }
        }
        return
    }

    # ---------- resolve devices ----------
    $targets = [ordered]@{}
    foreach ($t in $terms) {
        $found = @(Select-BestRegistration (Get-Paged '/devices' @{ search = $t }))
        $exact = @($found | Where-Object { (Get-Prop $_ 'deviceName') -ieq $t -or (Get-Prop $_ 'personEmail') -ieq $t })
        $pick = if ($exact.Count) { $exact } elseif ($found.Count -eq 1) { $found } else { @() }
        if (-not $pick.Count) {
            $why = if ($found.Count) { "ambiguous: $($found.Count) matches (" + (($found | ForEach-Object { Get-Prop $_ 'deviceName' }) -join ', ') + ')' } else { 'not found among devices connected in the last hour' }
            Add-Row $t $null $null 'SKIPPED' $null $why; Write-Warning "$t - $why"; continue
        }
        foreach ($d in $pick) {
            if (-not (Get-Prop $d 'eligible')) {
                $why = 'not eligible: ' + (Get-Prop $d 'ineligibleReason'); Add-Row $t $d $null 'SKIPPED' $null $why
                Write-Warning "$t / $(Get-Prop $d 'deviceName') - $why"; continue
            }
            $key = Get-Prop $d 'deviceId'
            if (-not $targets.Contains($key)) { $targets[$key] = [pscustomobject]@{ Term = $t; Dev = $d } }
        }
    }
    $list = @($targets.Values)
    if ($SkipCaptured -and $list.Count) {
        $cap = Get-CapturedIds
        $list = @($list | Where-Object {
                $id = ([string](Get-Prop $_.Dev 'deviceId')).ToLower()
                if ($cap.ContainsKey($id)) { Add-Row $_.Term $_.Dev $null 'SKIPPED' $null "already captured $($cap[$id])"; $false } else { $true }
            })
    }
    if (-not $list.Count) { Write-Warning $(if ($targets.Count) { 'Every eligible device already has a capture; nothing to start.' } else { 'No eligible devices to capture.' }); return }

    # ---------- quota ----------
    $q = (Invoke-Cf -Path '/quota').result
    if ($q -and $null -ne $q.quota) {
        $left = [int]$q.quota - [int]$q.quota_usage
        Write-Host "Capture quota: $($q.quota_usage) of $($q.quota) used, resets $($q.reset_time)."
        if ($list.Count -gt $left) {
            Write-Warning "Only $left capture(s) left in the quota; capturing the first $left of $($list.Count) devices."
            foreach ($x in $list[$left..($list.Count - 1)]) { Add-Row $x.Term $x.Dev $null 'SKIPPED' $null 'over quota' }
            $list = if ($left -gt 0) { @($list[0..($left - 1)]) } else { @() }
            if (-not $list.Count) { return }
        }
    }

    $names = ($list | ForEach-Object { Get-Prop $_.Dev 'deviceName' }) -join ', '
    if (-not $PSCmdlet.ShouldProcess("$($list.Count) device(s): $names", 'Start remote warp-diag capture')) {
        foreach ($x in $list) { Add-Row $x.Term $x.Dev $null 'NOT STARTED' $null 'WhatIf or declined' }
        return
    }

    # ---------- start captures, 10 per request ----------
    $started = (Get-Date).ToUniversalTime().AddMinutes(-2)
    $pending = @{}
    for ($i = 0; $i -lt $list.Count; $i += 10) {
        $chunk = @($list[$i..([Math]::Min($i + 9, $list.Count - 1))])
        $body = @{ commands = @($chunk | ForEach-Object {
                    $c = [ordered]@{ type = 'warp-diag'; device_id = (Get-Prop $_.Dev 'deviceId'); user_email = (Get-Prop $_.Dev 'personEmail'); args = @{ 'test-all-routes' = [bool]$TestAllRoutes } }
                    $reg = Get-Prop $_.Dev 'registrationId'; if ($reg) { $c.registration_id = $reg }
                    $c
                })
        }
        $res = @(Get-Items (Invoke-Cf -Method POST -Body $body))
        foreach ($c in $res) {
            $x = $chunk | Where-Object { (Get-Prop $_.Dev 'deviceId') -eq $c.device_id -and (-not $c.registration_id -or (Get-Prop $_.Dev 'registrationId') -eq $c.registration_id) } | Select-Object -First 1
            if ($x) { $pending[$c.id] = $x }
        }
        foreach ($x in $chunk) { if (-not ($pending.Values -contains $x)) { Add-Row $x.Term $x.Dev $null 'FAILED' $null 'API did not return a command for this device' } }
        Write-Host "Started $($res.Count) capture(s) ($([Math]::Min($i + 10, $list.Count)) of $($list.Count))."
    }

    # ---------- poll and download ----------
    $deadline = (Get-Date).AddMinutes($TimeoutMinutes)
    while ($pending.Count) {
        Start-Sleep -Seconds $PollSeconds
        $cmds = Get-Paged '' @{ command_type = 'warp-diag'; from = $started.ToString('o'); to = (Get-Date).ToUniversalTime().AddMinutes(1).ToString('o') }
        foreach ($c in $cmds) {
            if (-not $pending.ContainsKey($c.id)) { continue }
            $x = $pending[$c.id]
            if ($c.status -eq 'SUCCESS') {
                try { $p = Save-Capture $c $x.Dev; Add-Row $x.Term $x.Dev $c.id 'SUCCESS' (Split-Path $p -Leaf) '' }
                catch { Add-Row $x.Term $x.Dev $c.id 'NOT DOWNLOADED' '' ('capture finished but the download failed; rerun with -DownloadOnly later: ' + $_.Exception.Message) }
                $pending.Remove($c.id)
            }
            elseif ($c.status -eq 'FAILED') { Add-Row $x.Term $x.Dev $c.id 'FAILED' '' 'capture failed or timed out on the device'; $pending.Remove($c.id) }
        }
        $done = $list.Count - $pending.Count
        Write-Progress -Activity 'Remote warp-diag captures' -Status "$done of $($list.Count) finished" -PercentComplete (100 * $done / $list.Count)
        if ((Get-Date) -ge $deadline) { break }
    }
    Write-Progress -Activity 'Remote warp-diag captures' -Completed
    foreach ($k in @($pending.Keys)) { $x = $pending[$k]; Add-Row $x.Term $x.Dev $k 'TIMED OUT' '' "still pending after $TimeoutMinutes min; rerun with -DownloadOnly later" }
}
finally {
    if ($manifest.Count) {
        $mp = Join-Path $OutDir 'manifest.csv'
        $csv = @{ LiteralPath = $mp; Encoding = 'utf8' }; if ($PSVersionTable.PSVersion.Major -lt 6) { $csv.NoTypeInformation = $true }
        $manifest | Export-Csv @csv
        $ok = @($manifest | Where-Object { $_.file }).Count
        Write-Host "`n$ok zip(s) in $OutDir"
        Write-Host "Manifest: $mp"
        $manifest | Group-Object status | ForEach-Object { Write-Host ("  {0,-12} {1}" -f $_.Name, $_.Count) }
    }
}
