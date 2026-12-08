# cf-pin

**Put a local dashboard on the internet in one command — behind an email + PIN gate.**

[![license](https://img.shields.io/badge/license-Apache--2.0-blue.svg)](LICENSE)
[![python](https://img.shields.io/badge/python-3.9%2B-3776ab.svg)](bin/cf-pin)
[![deps](https://img.shields.io/badge/deps-cf%20%2B%20cloudflared-0ea5e9.svg)](#install)
[![inbound ports](https://img.shields.io/badge/inbound%20ports-0-brightgreen.svg)](#how-it-works)
[![ci](https://github.com/borealBytes/cf-pin/actions/workflows/ci.yml/badge.svg)](https://github.com/borealBytes/cf-pin/actions/workflows/ci.yml)

No firewall rules, no DNS zone file, no reverse proxy, no certificate to renew,
no inbound port. `cf-pin` opens an outbound tunnel to Cloudflare and wraps it in
a Cloudflare Access one-time-PIN login, so a visitor proves an email address
before they see a byte of your page.

```bash
cf-pin up dashboard.html --email user@email.com
```

That prints a URL. Send it. They type their email, get a six-digit PIN, and
they're in. Everyone else gets `403`.

```mermaid
flowchart LR
    V([Visitor]) -->|HTTPS| E[Cloudflare edge]
    E --> A{Access policy<br/>email + PIN}
    A -->|allowed| T[cloudflared tunnel]
    A -->|not on list| X([403 · no email sent])
    T --> O["127.0.0.1:PORT<br/>(loopback only)"]
    O --> D[your dashboard]
```

---

## Quick start

```bash
git clone https://github.com/borealBytes/cf-pin.git
cd cf-pin
./install.sh
cf-pin up examples/dashboard.html --email user@email.com
```

Three commands, about a minute. No account, no login, no DNS. Press `Ctrl-C` and
the link is dead.

## Why this instead of…

| Alternative | What it costs you |
|---|---|
| `ngrok http 3000` | a shared password or a whole OAuth account, not a per-person email allowlist |
| opening a firewall port | a public IP, a certificate, and something new to patch |
| a shared Drive/S3 link | no auth at all, or a link that works forever for whoever it gets forwarded to |
| Coder port sharing | every guest needs an account on your deployment |
| Cloudflare Tunnel by hand | five products in a dashboard, or a pile of API calls |

`cf-pin` is the "I just want to show someone this" path: one command, real auth,
nothing to operate.

## Install

```bash
git clone https://github.com/borealBytes/cf-pin.git
cd cf-pin
./install.sh
```

`install.sh` installs the Cloudflare CLI (`cf`), downloads `cloudflared`, and
links `cf-pin` into `~/.local/bin`, printing a PATH hint if that directory isn't
on your `PATH`.

**Requires:** Node.js 20+, Python 3.9+, `curl`. Linux and macOS.

Confirm the install:

```console
$ cf-pin init
cf-pin init
  cf          1.0.0-rc.9
  cloudflared 2026.12.0
  auth        not signed in — run 'cf-pin login' (only needed for --host)
```

## Use it

| I want to share… | Command |
|---|---|
| One HTML file | `cf-pin up report.html --email user@email.com` |
| A folder of files | `cf-pin up ./site --email user@email.com` |
| An app already running | `cf-pin up 3000 --email user@email.com` |
| Any local URL | `cf-pin up http://localhost:8501 --email user@email.com` |

`TARGET` is auto-detected: a path is served statically, a bare number is treated
as an already-listening port, `http(s)://` is passed through untouched. A single
file is served as `/`, so the link has no filename in it.

More than one person — repeat the flag:

```bash
cf-pin up report.html --email user@email.com --email teammate@email.com
```

Press `Ctrl-C` to take it down. The URL stops working immediately.

### Recipes

| What you built | How to serve it |
|---|---|
| Streamlit app | `streamlit run app.py --server.port 8501`, then `cf-pin up 8501 --email …` |
| Notebook export | `jupyter nbconvert --to html nb.ipynb`, then `cf-pin up nb.html --email …` |
| Vite / React dev server | `npm run dev -- --host 127.0.0.1 --port 5173`, then `cf-pin up 5173 --email …` |
| Static site build | `cf-pin up ./dist --email …` |
| One chart or report | `cf-pin up chart.html --email …` |

Dev servers that validate the `Host` header (Vite, Next) need the public hostname
allowlisted in their own config — the request arrives as
`your-host.example.com`, not `localhost`.

## Two modes

```mermaid
flowchart TD
    S[cf-pin up TARGET] --> H{--host given?}
    H -->|no| Q["Quick tunnel<br/>random *.trycloudflare.com<br/>no account, dies with the process"]
    H -->|yes| N["Named tunnel<br/>your own hostname<br/>stable, editable allowlist"]
    Q -.->|"need it tomorrow?"| N
```

| | **Quick** (default) | **Named** (`--host`) |
|---|---|---|
| Cloudflare account | not needed | required (`cf-pin login`) |
| URL | random `*.trycloudflare.com` | your own hostname |
| Lifetime | while the process runs | stable; restart-safe |
| Change who's allowed | restart with a new `--email` | `cf-pin allow` / `cf-pin deny` |
| Concurrent requests | 200 in flight | no such limit |
| Server-sent events | not supported | supported |
| Good for | one-off demos, reviews, a class exercise | anything you'll link to twice |

Named mode, once you own a domain on Cloudflare:

```bash
cf-pin login                                             # device-code sign-in, once
cf-pin up dashboard.html --host dash.example.com --email user@email.com
cf-pin allow --host dash.example.com --email teammate@email.com
cf-pin status --host dash.example.com
```

## What the visitor sees

```mermaid
sequenceDiagram
    autonumber
    actor V as Visitor
    participant B as Browser
    participant C as Cloudflare edge
    participant A as Access
    participant T as tunnel
    participant O as origin

    V->>B: opens the link
    B->>C: GET /
    C-->>B: 302 to team.cloudflareaccess.com
    B->>A: enters email
    A->>V: PIN by email (10 min, single use)
    V->>A: enters PIN
    A-->>B: signed session cookie
    B->>C: GET / with cookie
    C->>T: proxied request
    T->>O: 127.0.0.1:PORT
    O-->>V: the dashboard
```

An address that isn't on the allowlist gets *"That account does not have
access."* and **no email is sent** — the gate never confirms or denies who has
access. PINs are single-use and expire in ten minutes; a session lasts
`--session` (default `24h`).

## First-time sign-in (named mode only)

Quick mode needs **no account at all**. Named mode is tied to a Cloudflare
account, so you sign in once **per machine or workspace** — a fresh container or
devbox means signing in again.

```bash
cf-pin login
```

It prints a link and a short code:

```
https://dash.cloudflare.com/oauth2/device/verify
code: 9ciemkEp            (valid for 5 minutes)
```

Open the link, sign in to Cloudflare, paste the code, approve. Confirm with
`cf-pin init` — you want `auth  signed in as <you>` and your zone listed.

What to know:

- Credentials land in `~/.config/cloudflare/config/default.json` for your user on
  that machine. Nothing is shared between workspaces.
- The code expires in five minutes. If it lapses, run `cf-pin login` again.
- Seen `request_forbidden` / *"No CSRF value available in the session cookie"*?
  Open `https://dash.cloudflare.com` and sign in there **first**, then reopen the
  device link in that same tab. Private windows and in-app browsers break it.
- The sign-in grants the CLI access to your whole account. If that's too broad,
  create an API token with `Cloudflare Tunnel: Edit`,
  `Access: Apps and Policies: Edit`, `DNS: Edit` and save it instead:

  ```bash
  mkdir -p ~/.config/cf-pin && chmod 700 ~/.config/cf-pin
  printf '%s' 'TOKEN' > ~/.config/cf-pin/api-token && chmod 600 ~/.config/cf-pin/api-token
  ```

  `cf-pin` picks it up automatically and skips the device flow entirely.

## Managing who's allowed

Named tunnels keep the allowlist on the Access application, so it can be read
and changed without redeploying anything:

```console
$ cf-pin users --host dash.example.com
dash.example.com  (2 allowed, live)
  teammate@email.com
  user@email.com

$ cf-pin add --host dash.example.com --email grader@email.com
updated: grader@email.com, teammate@email.com, user@email.com

$ cf-pin remove --host dash.example.com --email teammate@email.com
removed teammate@email.com
still allowed (2): grader@email.com, user@email.com
```

`add`/`remove` are aliases for `allow`/`deny` — same command, friendlier names.
`users` reads the live policy from Cloudflare; if you're signed out it prints
the cached copy and labels it `[cached]`. Without `--host` it lists every
published host.

Quick tunnels have no application to edit — their allowlist is fixed when the
process starts, so changing it means restarting with a new `--email` and a new
URL. That's the main reason to move to `--host` once a link matters.

## Run it in the background (optional)

Named tunnels can come back by themselves after a reboot. `auto` picks a
mechanism that exists on the machine; you can force one:

```bash
cf-pin service install --host dash.example.com                    # auto
cf-pin service install --host dash.example.com --method cron      # force one
cf-pin service status  --host dash.example.com                    # + live gate check
cf-pin service print   --host dash.example.com --method shell     # inspect first
cf-pin service uninstall --host dash.example.com
```

| Method | Needs | Fires when | Notes |
|---|---|---|---|
| `systemd` | systemd user session | boot, before login (with linger) | `Restart=always`; best on a real server |
| `launchd` | macOS | login | LaunchAgent in `~/Library/LaunchAgents` |
| `cron` | `crontab` binary and a running cron | boot | `@reboot` line; does nothing if cron isn't running, which is common in containers |
| `shell` | a shell rc file | you open a shell | `.bashrc` / `.zshrc` / `.profile`; not a boot start |
| `script` | nothing | whatever calls it | writes `~/.config/cf-pin/autostart-<host>.sh` and tells you where to hook it |
| `auto` | — | — | systemd → launchd → cron → script, first that works |

All five run the same generated runner, which is idempotent: it checks `pgrep`
for an existing tunnel first, so calling it from `@reboot` *and* a login shell
starts exactly one tunnel.

What actually restarts depends on what you shared:

| You shared | After a reboot |
|---|---|
| a file (`cf-pin up page.html`) | **fully automatic.** cf-pin owns the static server and the tunnel, so it restarts both. |
| a folder (`cf-pin up ./site`) | **fully automatic.** Same reason. |
| an app you already run (`cf-pin up 3000`) | **tunnel only.** cf-pin never started your app and can't restart it. |
| a local URL (`cf-pin up http://localhost:8501`) | **tunnel only.** Same. |

So for an app, the service brings the *tunnel* back but the origin is on you:
give the app its own autostart (a systemd unit, `pm2`, a tmux session your
shell profile rebuilds, a devcontainer `postStartCommand`). If it isn't running,
the public URL serves `502` while `cf-pin status` still reports a healthy
tunnel — the tunnel is fine, the thing behind it is gone. `cf-pin start` warns
about exactly this when the port is dead.

In a container there is usually no systemd and no cron. `auto` detects that and
falls back to `script`, which writes the runner and tells you to call it from
whatever starts the box — a devcontainer `postStartCommand`, a Coder template
startup script, a `docker-compose` entrypoint. Nothing here can outlive the
container itself; the point is only that the tunnel comes back when the
container does.

## What `up --host` actually creates

Every step is idempotent: re-running `up` reuses what already exists instead of
creating a second tunnel or a second Access application.

```mermaid
flowchart LR
    Z[zone lookup] --> T[tunnel<br/>create or reuse]
    T --> R[ingress route<br/>hostname to origin]
    R --> D[proxied CNAME]
    D --> I[one-time-PIN<br/>identity provider]
    I --> P[Access app<br/>+ allow-email policy]
    P --> K[connector token]
    K --> U[cloudflared run]
```

## How it works

```
visitor ──TLS──▶ Cloudflare edge ──▶ Access (email OTP) ──▶ tunnel ──▶ 127.0.0.1:PORT
```

Given a file or folder, `cf-pin` starts a static file server from the standard
library on a free loopback port (from 8100 up), then runs `cloudflared` so
Cloudflare can reach that port over an already-established outbound connection.
Nothing binds to a public interface; there is no process listening on a port the
internet can dial.

State lives in `~/.config/cf-pin/state.json`, mode `0600`, including the
connector token for named tunnels. Delete that file and `cf-pin` forgets
everything — the Cloudflare-side resources stay where they are.

## Security model

What this gets you:

- every visitor is identified by an email address you chose in advance
- TLS from the browser to the edge, and an encrypted tunnel from the edge to your process
- no inbound port, no public IP, no certificate on your machine
- login events visible in the Cloudflare dashboard

What it does not get you:

- **Not a secret URL.** Quick-tunnel hostnames are short and end up in logs, chat
  and `Referer` headers. The allowlist is the control, not the URL.
- **Not a VPN.** Once someone is past the gate they see the whole app, not a
  filtered subset of it.
- **Not durable on its own.** The process owns the tunnel; if it dies, so does
  the link. Named tunnels only need `cf-pin start` to come back.
- **Not a data-protection story.** Anything your app renders is visible to
  whoever holds an allowed address — including a compromised inbox.

## Limits

- **Quick tunnels are rate-limited.** Firing several in a minute returns
  `429 Tunnelstore request failed`. Wait a minute and retry.
- **Quick-tunnel hostnames change every restart.** Never put one in a slide deck
  you'll show next week.
- **Quick tunnels cap at 200 in-flight requests** and don't support server-sent
  events. Anything that streams needs `--host`.
- **Corporate mail filters eat OTP emails** more often than you'd think. If a PIN
  never arrives, check spam, then try a second address.
- **Anything in a dev container dies with the container.** A named tunnel is only
  "permanent" if something runs `cf-pin start --host H` at boot.

## Troubleshooting

| Symptom | Fix |
|---|---|
| `429 Tunnelstore request failed` | quick tunnels are rate-limited; wait 60–120s |
| `403` when curling the URL | edge bot-check, not the gate — confirm in a browser |
| Page loads but is stale or 404s | origin died; `cf-pin start --host H` |
| PIN email never arrives | check spam, request a new code, try another address |
| `request_forbidden` on device login | sign in at dash.cloudflare.com first, then enter the code |
| `no zone in this account` | wrong account, or the token lacks `DNS: Edit` |

Full list with causes: [references/troubleshooting.md](references/troubleshooting.md).

## Commands

| Command | What it does |
|---|---|
| `cf-pin init` | install deps, show sign-in state and visible zones |
| `cf-pin login` | Cloudflare device-code sign-in (named mode) |
| `cf-pin up TARGET [--email] [--host]` | share a file, folder, port or URL |
| `cf-pin start --host H` | bring a named tunnel back after a reboot |
| `cf-pin allow --host H --email E` | add an address (`add` is the same command) |
| `cf-pin deny --host H --email E` | remove one (`remove` is the same command) |
| `cf-pin users [--host H]` | list the allowlist, live from Cloudflare |
| `cf-pin show` | what's published, its origin, and who's allowed |
| `cf-pin status [--host H]` | tunnel health + live gate check |
| `cf-pin stop --host H` | stop the local static origin |
| `cf-pin service install --host H` | systemd/launchd autostart for the tunnel (`uninstall`, `status`, `print`) |

## Project layout

```
bin/cf-pin                      the CLI — stdlib only, nothing to pip install
install.sh                      installs cf + cloudflared, links the CLI
examples/dashboard.html         self-contained demo page
references/troubleshooting.md   error-by-error fixes
SKILL.md                        agent-facing instructions
.github/workflows/ci.yml        compile, shell syntax, subcommand coverage
```

## License

Apache-2.0.
