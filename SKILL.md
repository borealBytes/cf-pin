---
name: cf-pin
description: Use when a local page must be shared on a gated public URL.
version: 1.0.0
author: Clayton Young / Superior Byte Works, LLC (@borealBytes)
license: Apache-2.0
platforms: [linux, macos]
metadata:
  hermes:
    tags: [cloudflare, tunnel, access, otp, sharing, dashboards]
    category: infrastructure
    related_skills: [expose-local-web-service]
---

# cf-pin

Share a local file, folder, port or URL on a public HTTPS link gated by an
email + one-time PIN. One binary, one command, no inbound port.

Use this whenever the ask is "let someone else look at what I built" — a
dashboard, a report, a notebook export, a dev server — and the audience is
small and known. Do not reach for DNS edits, reverse proxies, or firewall
rules first.

## Commands

```bash
cf-pin init                                            # install deps, check auth
cf-pin up report.html --email them@example.com          # quick: no account, random URL
cf-pin up 3000 --email them@example.com                 # quick: running app
cf-pin up report.html --host dash.example.com --email them@example.com   # named
cf-pin allow --host dash.example.com --email other@example.com
cf-pin show                                            # what's up, who's allowed
cf-pin status --host dash.example.com                  # health + live gate probe
```

`TARGET` is auto-detected: a path is served statically (a single file becomes
`/`), a bare number is treated as an already-listening port, and `http(s)://`
is passed through untouched.

## Choosing a mode

- No Cloudflare account, one-off demo, or you're about to close the laptop:
  **quick** (omit `--host`). Random hostname, dies with the process, allowlist
  fixed at launch.
- Anything you'll link to twice, or an allowlist that changes: **named**
  (`--host`). Needs `cf-pin login` once and a zone in that account. Stable
  hostname, `allow`/`deny` edit the live policy.

## Verify before you report success

Never trust the banner. A share is only working when the public URL answers
`302` to `*.cloudflareaccess.com`:

```bash
curl -s -o /dev/null -w '%{http_code} %{redirect_url}\n' https://HOST
```

`200` means the gate is missing — stop and fix the allowlist before sending the
link anywhere. `403` from the edge is a bot check on non-browser clients, not a
broken gate; confirm in a real browser.

## Rules

- **Ask what to expose.** Never publish the first port you find. List what's
  actually listening and confirm the target, the subdomain, and the initial
  emails before touching Cloudflare.
- **An empty allowlist locks everyone out.** Require at least one address.
- **Never take a token or password in chat.** If OAuth is unusable, have the
  user write a scoped token to `~/.config/cf-pin/api-token` (mode 600); `cf`
  picks it up as `CLOUDFLARE_API_TOKEN`.
- **Say what "permanent" means.** In a dev container the tunnel dies with the
  container unless something runs `cf-pin start` at boot.
- **Quick tunnels are rate-limited** (`429 Tunnelstore request failed`). Space
  attempts by a minute; don't loop restarts.

Full docs, errors and fixes: [README.md](README.md),
[references/troubleshooting.md](references/troubleshooting.md).
