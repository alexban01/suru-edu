# =============================================================================
# SURU-EDU — tier3-core Makefile
# Targets: test
#
# Usage:
#   make test      # run the Tier 3 script tests
# =============================================================================

SHELL := /bin/bash
TIER3_DIR := $(patsubst %/,%,$(dir $(abspath $(lastword $(MAKEFILE_LIST)))))

.PHONY: test

test:
	@bash $(TIER3_DIR)/scripts/tests/test-env-example-sources.sh
