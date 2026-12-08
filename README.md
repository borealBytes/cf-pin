# cf-pin

**Put a local dashboard on the internet in one command — behind an email + PIN gate.**

No firewall rules, no DNS zone file, no reverse proxy, no inbound port. `cf-pin`
opens an outbound tunnel to Cloudflare and wraps it in a Cloudflare Access
one-time-PIN login, so a visitor proves an email address before they see a byte
of your page.

```
cf-pin up dashboard.html --email myclassmate@school.edu
```

That prints a URL. Send it. They type their email, get a six-digit PIN, and
they're in. Everyone else gets `403`.

---

## Install

```
git clone https://github.com/claytonyoung-ELVTR/cf-pin.git
cd cf-pin
./install.sh
```

`install.sh` installs the Cloudflare CLI (`cf`), downloads `cloudflared`, and
links `cf-pin` into `~/.local/bin`. Requires Node.js 20+ and `curl`.

Then check it:

```
cf-pin init
```

## Use it

| I want to share... | Command |
|---|---|
| One HTML file | `cf-pin up report.html --email them@example.com` |
| A folder of files | `cf-pin up ./site --email them@example.com` |
| An app already running | `cf-pin up 3000 --email them@example.com` |
| Any local URL | `cf-pin up http://localhost:8501 --email them@example.com` |

Multiple people: repeat `--email`, or pass a comma list in one flag.

```
cf-pin up report.html --email a@school.edu --email b@school.edu
```

Press `Ctrl-C` to take it down. The URL stops working immediately.

## Two modes

| | **Quick** (default) | **Named** (`--host`) |
|---|---|---|
| Cloudflare account | not needed | required (`cf-pin login`) |
| URL | random `*.trycloudflare.com` | your own hostname |
| Lifetime | while the process runs | stable; restart-safe |
| Change who's allowed | restart with a new `--email` | `cf-pin allow` / `cf-pin deny` |
| Good for | one-off demos, class exercise, reviews | anything you'll link to twice |

Named mode, when you own a domain on Cloudflare:

```
cf-pin login                                        # device-code sign-in, once
cf-pin up dashboard.html --host dash.example.com --email me@example.com
cf-pin allow --host dash.example.com --email teammate@example.com
cf-pin status --host dash.example.com
```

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

## What the visitor sees

1. Opens your URL.
2. Redirected to `<your-team>.cloudflareaccess.com`, types their email.
3. Gets a PIN by email — single use, ten minutes.
4. Lands on your page, and stays signed in for `--session` (default 24h).

An address that isn't on the allowlist gets "That account does not have access."
and **no email is sent** — the gate doesn't confirm or deny who has access.

## How it works

```
visitor ──TLS──▶ Cloudflare edge ──▶ Access (email OTP) ──▶ tunnel ──▶ 127.0.0.1:PORT
                                                                       your dashboard
```

`cf-pin` starts a static file server on a free loopback port if you gave it a
file or folder, then runs `cloudflared` so Cloudflare can reach that port over
an already-established outbound connection. Nothing binds to a public
interface; there is no software listening on a port the internet can dial.

For `--host`, it also creates the tunnel, the proxied CNAME, the one-time-PIN
identity provider and the Access application with an allow-email policy — all
idempotent, so re-running `up` reuses what exists.

State lives in `~/.config/cf-pin/state.json` (mode `0600`), including the
connector token for named tunnels.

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
