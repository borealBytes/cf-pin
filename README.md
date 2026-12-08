# cf-pin

**Put a local dashboard on the internet in one command — behind an email + PIN gate.**

[![license](https://img.shields.io/badge/license-Apache--2.0-blue.svg)](LICENSE)
[![python](https://img.shields.io/badge/python-3.9%2B-3776ab.svg)](bin/cf-pin)
[![deps](https://img.shields.io/badge/deps-cf%20%2B%20cloudflared-0ea5e9.svg)](#install)
[![ports opened](https://img.shields.io/badge/inbound%20ports-0-brightgreen.svg)](#how-it-works)

No firewall rules, no DNS zone file, no reverse proxy, no inbound port. `cf-pin`
opens an outbound tunnel to Cloudflare and wraps it in a Cloudflare Access
one-time-PIN login, so a visitor proves an email address before they see a byte
of your page.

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

## Install

```bash
git clone https://github.com/borealBytes/cf-pin.git
cd cf-pin
./install.sh
```

`install.sh` installs the Cloudflare CLI (`cf`), downloads `cloudflared`, and
links `cf-pin` into `~/.local/bin`. Requires Node.js 20+ and `curl`.

Then check it:

```bash
cf-pin init
```

## Use it

| I want to share... | Command |
|---|---|
| One HTML file | `cf-pin up report.html --email user@email.com` |
| A folder of files | `cf-pin up ./site --email user@email.com` |
| An app already running | `cf-pin up 3000 --email user@email.com` |
| Any local URL | `cf-pin up http://localhost:8501 --email user@email.com` |

Multiple people: repeat `--email`, or pass a comma list in one flag.

```bash
cf-pin up report.html --email user@email.com --email teammate@email.com
```

Press `Ctrl-C` to take it down. The URL stops working immediately.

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
| Good for | one-off demos, class exercise, reviews | anything you'll link to twice |

Named mode, when you own a domain on Cloudflare:

```bash
cf-pin login                                        # device-code sign-in, once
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

An address that isn't on the allowlist gets "That account does not have access."
and **no email is sent** — the gate never confirms or denies who has access.

## What `up --host` actually creates

Every step is idempotent: re-running `up` reuses what already exists instead of
creating a second tunnel or a second app.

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

`cf-pin` starts a static file server on a free loopback port if you gave it a
file or folder, then runs `cloudflared` so Cloudflare can reach that port over
an already-established outbound connection. Nothing binds to a public
interface; there is no software listening on a port the internet can dial.

State lives in `~/.config/cf-pin/state.json` (mode `0600`), including the
connector token for named tunnels.

## Commands

| Command | What it does |
|---|---|
| `cf-pin init` | install deps, show sign-in state and visible zones |
| `cf-pin up TARGET [--email] [--host]` | share a file, folder, port or URL |
| `cf-pin start --host H` | bring a named tunnel back after a reboot |
| `cf-pin allow --host H --email E` | add an address to the allowlist |
| `cf-pin deny --host H --email E` | remove one |
| `cf-pin show` | what's published, its origin, and who's allowed |
| `cf-pin status [--host H]` | tunnel health + live gate check |
| `cf-pin stop --host H` | stop the local static origin |

## First-time sign-in (named mode only)

Quick mode needs **no account at all**. Named mode (`--host`) is tied to a
Cloudflare account, so you sign in once **per machine or workspace** — a fresh
container or devbox means signing in again.

```bash
cf-pin login
```

It prints a link and a short code:

```
https://dash.cloudflare.com/oauth2/device/verify
code: 9ciemkEp            (valid for 5 minutes)
```

Open the link, sign in to Cloudflare, paste the code, approve. Then confirm:

```bash
cf-pin init
#   auth        signed in as user@email.com
#   zones       example.com
```

What to know:

- Credentials are stored for your user on that machine
  (`~/.config/cloudflare/config/default.json`). Nothing is shared between
  workspaces, so a rebuilt container starts signed out.
- The code expires in five minutes. If it lapses, run `cf-pin login` again.
- Seen `request_forbidden` / "No CSRF value available in the session cookie"?
  Open `https://dash.cloudflare.com` and sign in there *first*, then reopen the
  device link in that same tab. Private windows and in-app browsers break it.
- The sign-in grants the CLI access to your whole account. If that's too broad,
  create an API token with `Cloudflare Tunnel: Edit`,
  `Access: Apps and Policies: Edit`, `DNS: Edit` and save it instead:

  ```bash
  mkdir -p ~/.config/cf-pin && chmod 700 ~/.config/cf-pin
  printf '%s' 'TOKEN' > ~/.config/cf-pin/api-token && chmod 600 ~/.config/cf-pin/api-token
  ```

  `cf-pin` picks it up automatically and skips the device flow entirely.

## Caveats

- **Quick tunnels are rate-limited.** Firing several in a minute returns
  `429 Tunnelstore request failed`. Wait a minute and retry.
- **Quick-tunnel hostnames change on every restart.** Never put one in a slide
  deck you'll show next week.
- **Corporate mail filters eat OTP emails** more often than you'd think. If a
  PIN never arrives, check spam, then try a second address.
- **Anything running in a dev container dies with the container.** A named
  tunnel is only "permanent" if something starts `cf-pin start` at boot.

See [references/troubleshooting.md](references/troubleshooting.md) for the
error-by-error fixes.

## License

Apache-2.0.
