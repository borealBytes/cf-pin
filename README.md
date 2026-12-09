# cf-pin 📌

> **A PIN gate for local pages — one command puts a file, folder or dev server on a public URL behind an email + one-time PIN, served through a Cloudflare Tunnel.**

`cf-pin` publishes a file, a folder, or an app already running on your machine to
a public HTTPS URL gated by **Cloudflare Access**. You name the email addresses;
everyone else is refused before a single byte of your page is served. No firewall
change, no hand-written DNS record, no reverse proxy, no certificate, no inbound
port.

[![license](https://img.shields.io/badge/license-Apache--2.0-blue.svg)](LICENSE)
[![python](https://img.shields.io/badge/python-3.9%2B-3776ab.svg)](skills/cf-pin/scripts/cf-pin)
[![inbound ports](https://img.shields.io/badge/inbound%20ports-0-brightgreen.svg)](#how-it-works)
[![ci](https://github.com/borealBytes/cf-pin/actions/workflows/ci.yml/badge.svg)](https://github.com/borealBytes/cf-pin/actions/workflows/ci.yml)

**Why people use it**

- 🔒 **Private by default** — a per-person email allowlist, not a shared password or a link that leaks.
- ⚡ **One command** — `cf-pin up dashboard.html --email them@example.com`, done in seconds.
- 🧱 **Nothing to operate** — no nginx, no cert renewal, no exposed port to patch.
- 🤝 **Works where you work** — laptop, devcontainer, Coder workspace, CI box.

| At a glance | |
|---|---|
| **Public URL** | random `*.trycloudflare.com`, or your own hostname with `--host` |
| **Who gets in** | only the email addresses you list — each one gets a one-time PIN |
| **Setup** | nothing for quick mode; one Cloudflare sign-in for your own domain |
| **Cost** | $0 — Cloudflare's free tier covers 50 users per account |

**Which setup?** Pick the smallest thing that solves the problem:

| Who needs it | Use | What it costs you |
|---|---|---|
| **Only you**, on this machine or in this workspace | **nothing** — open `localhost:PORT`, or Coder's port-forward / `ssh -L` | zero setup, no Cloudflare at all |
| Someone else, **for an hour** | quick tunnel (no `--host`) | no account; random URL that dies with the process |
| **Anyone, durably** — a deployed or production-facing page | **named tunnel (`--host`)** ← recommended default | one Cloudflare sign-in, stable URL, editable allowlist |

Named is the one to reach for whenever the link has to survive the day: it keeps
the same hostname, lets you add and remove people later, and comes back after a
restart. Quick tunnels exist for throwaway tests, and localhost is all you need
when you are the only viewer.

```bash
cf-pin up dashboard.html --email user@email.com
```

That prints a URL. Send it. They type their email, get a PIN, and they're in.
Everyone else gets `403`. Press `Ctrl-C` and the link is gone.

```mermaid
flowchart TD
    V([Visitor]) -->|HTTPS| E[Cloudflare]
    E --> A{Email + PIN<br/>valid?}
    A -->|allowed| T[tunnel] --> O["127.0.0.1:PORT"] --> D[your page]
    A -->|denied| X([403])
```

---

## 🚀 Quick start

```bash
git clone https://github.com/borealBytes/cf-pin.git
cd cf-pin
./install.sh
cf-pin up skills/cf-pin/assets/dashboard.html --email user@email.com
```

Three commands, about a minute. No account, no login, no DNS.

**Requires:** Node.js 20+, Python 3.9+, `curl`. Linux and macOS.

`install.sh` installs the Cloudflare CLI (`cf`), downloads `cloudflared`, and
links `cf-pin` into `~/.local/bin`, printing a PATH hint if that directory isn't
on your `PATH`. Verify with:

```console
$ cf-pin init
  cf          1.0.0-rc.9
  cloudflared 2026.12.0
  auth        not signed in — run 'cf-pin login' (only needed for --host)
```

## 🤖 Install as a Hermes skill

If you use [Hermes Agent](https://hermes-agent.nousresearch.com), let the agent
install it for you — the skill carries the same CLI and the same rules about
which mode to pick:

```bash
hermes skills install borealBytes/cf-pin/skills/cf-pin
```

The community copy scans as **CAUTION** — the installer downloads two binaries —
so Hermes asks before installing; add `--force` to accept. The official listing
(PR open) carries built-in trust and needs no flag.

Then just ask in plain language: *"put dashboard.html online for
user@email.com"*. Hermes security-scans the skill before enabling it.

Prefer it to show up in skill search too? Add the repo as a tap:

```bash
hermes skills tap add borealBytes/cf-pin
```

## 🧱 Layout and other harnesses

This is a **multi-skill repo**: one self-contained folder per skill under
`skills/`, each with its own `SKILL.md`, `scripts/`, `references/` and `assets/`.
Adding a second skill means creating `skills/<name>/SKILL.md` — nothing else
needs rewiring, and `hermes skills tap add borealBytes/cf-pin` picks it up.

The layout follows the Agent Skills convention (a directory with `SKILL.md` plus
optional `scripts/`, `references/`, `assets/`), so it is not Hermes-only:

| Harness | How to use it |
|---|---|
| Hermes Agent | `hermes skills install borealBytes/cf-pin/skills/cf-pin` |
| Claude Code and other `SKILL.md` agents | copy or symlink `skills/cf-pin` into that agent's skills directory |
| Any agent, or a human | `git clone` + `./install.sh`, then it is just a CLI on `PATH` |

Nothing in the skill depends on Hermes tooling: `scripts/cf-pin` is stdlib
Python, and the installer is plain bash.

## 🧩 What you can share

| You have | Command |
|---|---|
| One HTML file | `cf-pin up report.html --email user@email.com` |
| A folder of files | `cf-pin up ./site --email user@email.com` |
| An app already running | `cf-pin up 3000 --email user@email.com` |
| Any local URL | `cf-pin up http://localhost:8501 --email user@email.com` |

`TARGET` is auto-detected: a path is served statically, a bare number is treated
as an already-listening port, `http(s)://` is passed through untouched. A single
file is served as `/`, so the link carries no filename.

More than one person — repeat the flag:

```bash
cf-pin up report.html --email user@email.com --email teammate@email.com
```

**Recipes**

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

## 🧭 Two modes

```mermaid
flowchart TD
    who{Who needs to see it?} -->|just me| L["localhost<br/>no tunnel needed"]
    who -->|someone else, briefly| Q["Quick tunnel<br/>random URL, no account"]
    who -->|anyone, durably| N["Named tunnel<br/>stable URL<br/>editable allowlist"]
```

Named (`--host`) is the recommended default for anything deployed or
production-facing. Quick is a test tool. If you are the only viewer, skip both
and use localhost.

| | **Quick** (default) | **Named** (`--host`) |
|---|---|---|
| Cloudflare account | not needed | required (`cf-pin login`) |
| URL | random `*.trycloudflare.com` | your own hostname |
| Lifetime | while the process runs | stable; restart-safe |
| Change who's allowed | restart with a new `--email` | `cf-pin add` / `cf-pin remove` |
| Concurrent requests | 200 in flight | no such limit |
| Server-sent events | not supported | supported |
| Good for | one-off demos, reviews, a class exercise | anything you'll link to twice |

Named mode, once you own a domain on Cloudflare:

```bash
cf-pin login                                             # device-code sign-in, once
cf-pin up dashboard.html --host dash.example.com --email user@email.com
cf-pin add --host dash.example.com --email teammate@email.com
cf-pin status --host dash.example.com
```

## 👀 What the visitor sees

```mermaid
sequenceDiagram
    autonumber
    actor V as Visitor
    participant A as Cloudflare Access
    participant T as tunnel
    participant O as origin

    V->>A: opens the link
    A->>V: PIN by email (10 min, single use)
    V->>A: email + PIN
    A-->>V: session cookie, redirected
    V->>T: GET / with cookie
    T->>O: 127.0.0.1:PORT
    O-->>V: the dashboard
```

An address that isn't on the allowlist gets *"That account does not have
access."* and **no email is sent** — the gate never confirms or denies who has
access. PINs are single-use and expire in ten minutes; a session lasts
`--session` (default `24h`).

## 🔑 First-time sign-in (named mode only)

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

| Gotcha | What to do |
|---|---|
| Code expired | run `cf-pin login` again; codes live five minutes |
| `request_forbidden` / "No CSRF value available in the session cookie" | sign in at `dash.cloudflare.com` **first**, then reopen the device link in that tab — private windows and in-app browsers break it |
| Want less than full account access | create an API token with `Cloudflare Tunnel: Edit`, `Access: Apps and Policies: Edit`, `DNS: Edit` and save it to `~/.config/cf-pin/api-token` (mode 600); `cf-pin` picks it up instead |

Credentials land in `~/.config/cloudflare/config/default.json` for your user on
that machine. Nothing is shared between workspaces.

Zero Trust (Access) is set up for you: a `<team>.cloudflareaccess.com` login
domain is created on the first `--host` publish if the account has never used
Access, and `cf-pin init` reports whether it exists. Free plan, 50 users.

## 👥 Who's allowed

Named tunnels keep the allowlist on the Access application, so it is readable and
editable without redeploying anything:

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
`users` reads the live policy; signed out, it prints the cached copy labelled
`[cached]`. Without `--host` it lists every published host.

Quick tunnels have no application to edit — the allowlist is fixed when the
process starts, so changing it means a restart, a new `--email`, and a new URL.
That is the main reason to move to `--host` once a link matters.

## ⏱️ Autostart (optional)

Named tunnels can come back by themselves. `auto` picks a mechanism that exists
on the machine; you can force one:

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
| `cron` | `crontab` and a running cron | boot | does nothing if cron isn't running — common in containers |
| `shell` | a shell rc file | you open a shell | `.bashrc` / `.zshrc` / `.profile`; not a boot start |
| `script` | nothing | whatever calls it | writes `~/.config/cf-pin/autostart-<host>.sh` |
| `auto` | — | — | systemd → launchd → cron → script, first that works |

All five exec the same generated runner, which is idempotent — it checks `pgrep`
first, so double-hooking `@reboot` *and* a login shell still starts one tunnel.

**What actually restarts depends on what you shared:**

| You shared | After a reboot |
|---|---|
| a file or folder | ✅ **fully automatic** — cf-pin owns the static server and the tunnel |
| an app (`--port`, `--url`) | ⚠️ **tunnel only** — cf-pin never started your app and can't restart it |

For an app, give it its own autostart (a systemd unit, `pm2`, a tmux session your
profile rebuilds, a devcontainer `postStartCommand`). Otherwise the URL serves
`502` while `cf-pin status` still reports a healthy tunnel — the tunnel is fine,
the thing behind it is gone. `cf-pin start` warns about exactly this when the
port is dead.

Containers usually have neither systemd nor cron, so `auto` lands on `script` and
tells you to call it from whatever starts the box. Nothing can outlive the
container itself; the point is only that the tunnel returns with it.

## 🛠️ What `up --host` creates

Idempotent end to end: re-running `up` reuses what exists instead of creating a
second tunnel or a second Access application.

```mermaid
flowchart TD
    Z[zone lookup] --> ZT[Zero Trust org<br/>created if missing]
    ZT --> T[tunnel create/reuse]
    T --> R[ingress route] --> D[proxied CNAME]
    D --> I[OTP identity provider]
    I --> P[Access app + policy] --> K[connector token]
    K --> U[cloudflared run]
```

## ⚙️ How it works

```
visitor ──TLS──▶ Cloudflare edge ──▶ Access (email OTP) ──▶ tunnel ──▶ 127.0.0.1:PORT
```

Given a file or folder, `cf-pin` starts a static file server from the Python
standard library on a free loopback port (from 8100 up), then runs `cloudflared`
so Cloudflare can reach that port over an already-established outbound
connection. Nothing binds to a public interface; there is no process listening on
a port the internet can dial.

State lives in `~/.config/cf-pin/state.json`, mode `0600`, including the connector
token for named tunnels. Delete it and `cf-pin` forgets everything — the
Cloudflare-side resources stay where they are.

## 🛡️ Security model

| ✅ What this gets you | ❌ What it doesn't |
|---|---|
| every visitor is identified by an email you chose in advance | **not a secret URL** — quick-tunnel hostnames land in logs, chat and `Referer` headers; the allowlist is the control, not the URL |
| TLS to the edge, encrypted tunnel to your process | **not a VPN** — past the gate, they see the whole app, not a filtered subset |
| no inbound port, no public IP, no cert on your machine | **not durable on its own** — the process owns the tunnel; named tunnels return with `cf-pin start` |
| login events visible in the Cloudflare dashboard | **not data protection** — anything your app renders is visible to whoever holds an allowed address, including a compromised inbox |

## ⚠️ Limits

- **Quick tunnels are rate-limited.** A few in a minute returns `429 Tunnelstore request failed`. Wait 60–120s.
- **Quick-tunnel hostnames change every restart.** Never put one in a slide deck for next week.
- **Quick tunnels cap at 200 in-flight requests** and don't support server-sent events. Anything that streams needs `--host`.
- **Corporate mail filters eat OTP emails** more often than you'd think. Check spam, then try another address.
- **Anything in a dev container dies with the container.** A named tunnel is only "permanent" if something runs `cf-pin start` at boot.

## 🩺 Troubleshooting

| Symptom | Fix |
|---|---|
| `429 Tunnelstore request failed` | quick tunnels are rate-limited; wait 60–120s |
| `403` when curling the URL | edge bot-check, not the gate — confirm in a browser |
| Page loads but is stale or 404s | origin died; `cf-pin start --host H` |
| PIN email never arrives | check spam, request a new code, try another address |
| `request_forbidden` on device login | sign in at dash.cloudflare.com first, then enter the code |
| `no zone in this account` | wrong account, or the token lacks `DNS: Edit` |

Full list with causes: [skills/cf-pin/references/troubleshooting.md](skills/cf-pin/references/troubleshooting.md).

## 📖 Commands

| Command | What it does |
|---|---|
| `cf-pin init` | install deps, show sign-in state and visible zones |
| `cf-pin login` | Cloudflare device-code sign-in (named mode) |
| `cf-pin up TARGET [--email] [--host]` | share a file, folder, port or URL |
| `cf-pin start --host H` | bring a named tunnel back after a reboot |
| `cf-pin users [--host H]` | list the allowlist, live from Cloudflare |
| `cf-pin add --host H --email E` | add an address (`allow` is the same command) |
| `cf-pin remove --host H --email E` | remove one (`deny` is the same command) |
| `cf-pin show` | what's published, its origin, and who's allowed |
| `cf-pin status [--host H]` | tunnel health + live gate check |
| `cf-pin service install --host H` | autostart for the tunnel (`--method`, `status`, `print`, `uninstall`) |
| `cf-pin stop --host H` | stop the local static origin |

## 📁 Project layout

```
skills/cf-pin/                          the skill — everything below ships with it
skills/cf-pin/SKILL.md                  agent-facing instructions
skills/cf-pin/scripts/cf-pin            the CLI — stdlib only, nothing to pip install
skills/cf-pin/scripts/install.sh        installs cf + cloudflared, links the CLI
skills/cf-pin/references/               error-by-error fixes
skills/cf-pin/assets/dashboard.html     self-contained demo page
install.sh                              thin wrapper → skills/cf-pin/scripts/install.sh
.github/workflows/ci.yml                compile, shell syntax, subcommand + template checks
```

## 🤝 Contributing

One source of truth: the skill lives in `skills/cf-pin/`. This README, the
community install, and the official copy under `optional-skills/` in
`NousResearch/hermes-agent` are all generated from or synced to it.

- Change map and release steps: [CONTRIBUTING.md](CONTRIBUTING.md)
- Agent instructions for this repo: [AGENTS.md](AGENTS.md)
- Ship a change to the official skill: `./scripts/sync-official.sh`

## License

Apache-2.0.
