# WARP diag explorer

A browser-only analyser for Cloudflare WARP / Cloudflare One Client diag zips from Linux, Windows and macOS. Drop a `warp-diag` zip on the page to get:

- a plain-English headline and findings, ranked critical → info
- a per-minute chart of the daemon logs, with problem windows shaded
- merged, filterable logs, a file browser and device facts
- a Markdown summary you can copy

It was built after Cloudflare's dashboard diagnostic reported "no issues" on a diag where a stale GUI, left running after a package upgrade, was flooding the daemon with IPC requests.

## Privacy

Everything happens in the browser. The page makes no network requests apart from loading its fonts, and `public/_headers` sets `connect-src 'none'` so it can't send a diag anywhere. Never commit a real diag: `.gitignore` blocks `*.zip`.

## Layout

| Path | What it is |
|---|---|
| `public/index.html` | The whole app: one file, no dependencies |
| `public/_headers` | Security headers served by Workers static assets |
| `wrangler.jsonc` | Worker config (static assets only, no script) |
| `fixtures/make-fixtures.ps1` | Builds synthetic Windows and macOS diags in `fixtures/out/` |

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
