# Every check. CI runs `make verify` and nothing else, so both run the same checks (ADR-007).
# Tools come from PATH locally; CI installs pinned, checksum-verified versions
# (hack/install-tools.sh), so a local run may use other tool versions.
.PHONY: verify lint lint-workflows lint-workflows-security lint-shell check-uses check-strict-mode check-public test help

verify: lint check-uses check-strict-mode check-public test ## run every check

lint: lint-workflows lint-workflows-security lint-shell ## all linters

lint-workflows: ## actionlint on workflows (and shellcheck on their run blocks)
	actionlint -color

lint-workflows-security: ## zizmor, fail on medium and above
	zizmor --offline --min-severity medium .

lint-shell: ## shellcheck on every shell script (*.sh or a bash/sh shebang) and every composite run block (**/action.y*ml)
	hack/shell-files.sh > .shell-files.tmp
	xargs -0 shellcheck -- < .shell-files.tmp
	@rm -f .shell-files.tmp
	hack/shellcheck-actions.sh

check-uses: ## fail on any uses: that is not local, or any uses: inside an action (ADR-002)
	hack/check-uses.sh

check-strict-mode: ## every bash run block starts with set -euo pipefail
	hack/check-strict-mode.sh

check-public: ## this repository is public: no internal tracker keys
	hack/check-public.sh

test: ## hack/*_test.sh: every check is shown to fail on a bad input
	@set -e; for t in hack/*_test.sh; do echo "== $$t"; bash "$$t"; done

help: ## list targets
	@grep -E '^[a-z-]+:.*## ' $(MAKEFILE_LIST) | sed 's/:.*## /\t/'
