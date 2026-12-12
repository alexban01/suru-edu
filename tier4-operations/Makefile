# =============================================================================
# SURU-EDU — tier4-operations Makefile
# Targets: test
#
# Usage:
#   make test      # run the Tier 4 script tests
#   sudo make test # also checks the root-only branch (key chowned to 101:101)
# =============================================================================

SHELL := /bin/bash
TIER4_DIR := $(patsubst %/,%,$(dir $(abspath $(lastword $(MAKEFILE_LIST)))))

.PHONY: test

test:
	@bash $(TIER4_DIR)/frontdoor/proxy/scripts/tests/test-frontdoor-key-owner.sh
