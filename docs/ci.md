# Checks, and why nothing merges without them

Every gate runs in one workflow (`.github/workflows/ci.yml`) so that the image
build can depend on all of them. A build that starts before validation finishes
is a build whose result means nothing.

| Job (the check name) | What it proves | Tool |
|---|---|---|
| `Validate shell scripts` | Every `*.sh` parses and passes static analysis at warning severity | ShellCheck 0.12, `bash -n` |
| `Validate repository data` | JSON/CSV/TSV/YAML parse, scripts have shebangs and the executable bit, no tracked file over 5 MB | `tools/check_repo.py` |
| `Lint Dockerfile` | No Dockerfile smells (pinned base, sane instructions) | hadolint 2.16 |
| `Scan for secrets` | Nothing resembling a key or token in the working tree or history | gitleaks 8.30 |
| `Scan dependencies for vulnerabilities` | No CRITICAL/HIGH, fixable vulnerability or misconfiguration | Trivy 0.77 |
| `Build container image` | The Dockerfile builds and the resulting image runs `/bin/sh` | Docker |

`Build container image` declares `needs:` on the five above, so it cannot start
early and a failure upstream stops it.

## Running the same checks locally

```bash
make check      # every gate except the build
make build      # stub rootfs + docker build + smoke run
```

`make check` pulls the same pinned tool versions the workflow uses.

## The one accepted exception

Trivy's `DS-0002` ("specify a non-root USER") is suppressed for
`docker/Dockerfile.rootfs` in `.trivyignore.yaml`, with a reason and an expiry.
The image is a vendor router root filesystem — `/sbin/init` and the firmware
daemons require root — so the alternative is an image that cannot boot. The
exception is scoped to that single path and lapses 2027-06-30.

## Merge policy

`main` requires every job above as a status check, on an up-to-date branch,
through a pull request. Force pushes and deletions are disabled. The same rules
apply to administrators, so a red check cannot be bypassed — the way out of a
broken gate is to fix the workflow in a branch that still passes, or to
temporarily remove the requirement deliberately.

## Dependabot

`.github/dependabot.yml` keeps two ecosystems current, weekly, grouped to avoid
a PR storm: `github-actions` and `docker` (the base images used by the build).
The `pip` ecosystem is deliberately absent until M1 lands a `pyproject.toml` —
Dependabot reports a hard failure for an ecosystem with no manifest, and a red
Dependabot run in the Actions tab is worse than a missing one. Dependabot PRs
run the same gates as anything else; a bump that breaks the build fails visibly.
