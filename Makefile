# Local parity with .github/workflows/ci.yml. Run `make check` before pushing.
SHELL := /bin/bash
.ONESHELL:
SHELLCHECK_VERSION ?= v0.12.0
HADOLINT_VERSION  ?= v2.16.1
GITLEAKS_VERSION  ?= v8.30.1
TRIVY_VERSION     ?= 0.77.0

.PHONY: check shell repo dockerfile secrets vulns build clean

check: shell repo dockerfile secrets vulns ## run every gate except the image build

shell: ## shellcheck + bash -n
	@scripts=$$(git ls-files '*.sh'); [ -n "$$scripts" ] || { echo "no shell scripts"; exit 0; }
	@docker run --rm -v "$$PWD:/mnt" -w /mnt "koalaman/shellcheck:$(SHELLCHECK_VERSION)" -x -S warning $$scripts
	@for f in $$scripts; do bash -n "$$f" || exit 1; done

repo: ## JSON/CSV/YAML, shebangs, executable bits, size limits
	@python3 tools/check_repo.py

dockerfile: ## hadolint
	@docker run --rm -v "$$PWD:/mnt" -w /mnt "hadolint/hadolint:$(HADOLINT_VERSION)" hadolint docker/Dockerfile.rootfs

secrets: ## gitleaks over the full history
	@docker run --rm -v "$$PWD:/repo" "zricethezav/gitleaks:$(GITLEAKS_VERSION)" detect --source /repo --redact --no-banner --exit-code 1

vulns: ## trivy fs, with the documented exception in .trivyignore.yaml
	@mkdir -p "$${TMPDIR:-/tmp}/trivy-cache"
	@docker run --rm -v "$$PWD:/repo" -v "$${TMPDIR:-/tmp}/trivy-cache:/cache" -e TRIVY_CACHE_DIR=/cache \
		"aquasec/trivy:$(TRIVY_VERSION)" fs --scanners vuln,misconfig --severity CRITICAL,HIGH \
		--ignore-unfixed --skip-dirs .git --ignorefile /repo/.trivyignore.yaml --exit-code 1 /repo

build: ## assemble the stub rootfs and build the image
	@rm -rf rootfs rootfs.tar.gz
	@cid=$$(docker create busybox:1.36 true) && docker export "$$cid" > rootfs.tar.gz && docker rm -f "$$cid" >/dev/null
	@docker build -f docker/Dockerfile.rootfs -t virtual-router:local .
	@docker run --rm --entrypoint /bin/sh virtual-router:local -c 'echo image ok'

clean: ## remove build leftovers
	@rm -rf rootfs rootfs.tar.gz
