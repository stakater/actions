# Every check. CI runs `make verify` and nothing else, so local and CI agree (ADR-007).
# Tools come from PATH; CI installs pinned, checksum-verified ones (hack/install-tools.sh).
.PHONY: verify lint lint-workflows lint-workflows-security lint-shell check-uses test help

verify: lint check-uses test ## run every check

lint: lint-workflows lint-workflows-security lint-shell ## all linters

lint-workflows: ## actionlint on workflows (and shellcheck on their run blocks)
	actionlint -color

lint-workflows-security: ## zizmor, fail on medium and above
	zizmor --offline --min-severity medium .

lint-shell: ## shellcheck on hack/*.sh and on every */action.yml run block
	shellcheck hack/*.sh
	hack/shellcheck-actions.sh

check-uses: ## fail on any uses: that is not local (ADR-002)
	hack/check-uses.sh

test: ## hack/*_test.sh: every check is shown to fail on a bad input
	@set -e; for t in hack/*_test.sh; do echo "== $$t"; bash "$$t"; done

help: ## list targets
	@grep -E '^[a-z-]+:.*## ' $(MAKEFILE_LIST) | sed 's/:.*## /\t/'
