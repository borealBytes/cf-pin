# Contributing

The skill lives in exactly one place: `skills/cf-pin/`. Everything else — the
repo README, the community registry, the official `optional-skills` copy — is
generated from or synced to it. **Never hand-edit the official tree.**

## Where a change goes

| You are changing | Edit |
|---|---|
| what the agent is told, when to use it | `skills/cf-pin/SKILL.md` |
| CLI behaviour, flags, output | `skills/cf-pin/scripts/cf-pin` |
| install steps, dependency versions | `skills/cf-pin/scripts/install.sh` |
| error messages people hit | `skills/cf-pin/references/troubleshooting.md` |
| what a stranger reads first | `README.md` |
| the demo page | `skills/cf-pin/assets/dashboard.html` |

## Before you commit

```bash
python3 -m py_compile skills/cf-pin/scripts/cf-pin
bash -n skills/cf-pin/scripts/install.sh
./skills/cf-pin/scripts/cf-pin --version
./skills/cf-pin/scripts/cf-pin --help
for c in init login up start allow deny users show status stop service; do
  ./skills/cf-pin/scripts/cf-pin "$c" --help >/dev/null || echo "missing: $c"
done
```

CI runs the same checks plus rendering every autostart template against a
throwaway `HOME`. Quick tunnels are rate-limited per IP (roughly one a minute),
so don't loop them in tests.

Bump `version:` in `skills/cf-pin/SKILL.md` when behaviour changes — that is what
users see in the marketplace and in `hermes skills check`.

## Shipping an update

### 1. Community registry (`skills.sh`)

Nothing to publish. skills.sh indexes the GitHub repo, so a push to `main` is the
release. Confirm it resolves:

```bash
hermes skills inspect borealBytes/cf-pin/skills/cf-pin
```

Installs from the community tier scan as **CAUTION** (the installer downloads two
binaries) and need `--force`. That is expected, not a failure.

### 2. Official Hermes skill (`optional-skills`)

The official copy is a **vendored snapshot** of `skills/cf-pin` inside
`NousResearch/hermes-agent`, stamped with the commit it came from. It is not
maintained by hand and it is not a submodule (their CI doesn't check submodules
out, and their docs generator only sees files on disk).

```bash
./scripts/sync-official.sh              # rebuild, regenerate docs, push the PR branch
./scripts/sync-official.sh --dry-run    # stop before pushing
```

What it does:

1. syncs your fork of `hermes-agent` with upstream `main`;
2. resets the PR branch to upstream `main`;
3. `rsync`s `skills/cf-pin/` into `optional-skills/devops/cf-pin/`;
4. runs their `website/scripts/generate-skill-docs.py` (catalog + per-skill page + sidebar);
5. commits as `Add cf-pin skill: … Vendored from borealBytes/cf-pin@<sha>`;
6. force-pushes the branch, which updates the open PR.

If the PR has already been merged, follow with a new PR: set `BRANCH` to a fresh
name and open it against `main`.

```bash
BRANCH=update-cf-pin-2 ./scripts/sync-official.sh
gh pr create --repo NousResearch/hermes-agent --base main \
  --head borealBytes:update-cf-pin-2 --title "Update cf-pin skill" --body "Vendored from borealBytes/cf-pin@$(git rev-parse --short HEAD)."
```

Never edit `optional-skills/devops/cf-pin` directly — the next sync overwrites it,
and a review that changes it will drift from this repo.

## Style

Conventional commits (`feat:`, `docs:`, `fix:`, `refactor:`). CLI output goes
through the `step(label, message)` helper so `init`, `service` and `up` line up.
Comments explain *why*, not *what*.

## Licence

Contributions land under Apache-2.0, the repo's licence.
