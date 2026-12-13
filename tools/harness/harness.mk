# Harness targets. Included by the repository Makefile:
#   -include tools/harness/harness.mk
.PHONY: ci check verify review sync tools install-hooks

ci:            ## every local check before a push: harness checks + verification by asset type + the repository's tests
	bash tools/harness/ci-local.sh $(ARGS)

check:         ## harness checks: AGENTS.md budget, rule index, named paths, adapters in sync, hook configuration, hidden characters
	bash tools/harness/check.sh

verify:        ## verification by asset type: [ARGS='--only shell' | '--changed upstream/main' | --strict | --list]
	bash tools/harness/verify.sh $(ARGS)

review:        ## independent review of the committed change against its base: [ARGS='--base upstream/main']
	bash tools/harness/review-local.sh $(ARGS)

sync:          ## after editing a skill, role or scoped rule: regenerate the per-tool copies
	bash tools/harness/sync.sh

tools:         ## which AI tools this clone is set up for: make tools | make tools TOOLS=claude[,copilot] (maintainers)
	bash tools/harness/tools.sh $(if $(TOOLS),set $(TOOLS),show) $(ARGS)

install-hooks: ## once per clone: git hooks for the commit and push rules
	git config core.hooksPath .githooks
	-git remote set-head origin --auto >/dev/null 2>&1
	@echo "git hooks installed (core.hooksPath=.githooks)"
