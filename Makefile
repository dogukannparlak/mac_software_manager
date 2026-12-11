.PHONY: sync check test-shell test-swift lint release-check

SCRIPTS := setup_mac.sh uninstall.sh update_system.1h.sh lib/*.sh tools/*.sh GuideApp/run.sh

## Synchronize version strings, bundled EngineResources, and SHA256SUMS
sync:
	./tools/sync_version.sh
	./tools/sync_engine_resources.sh
	./tools/generate_checksums.sh

## Fast read-only checks (syntax, versions, EngineResources, checksums)
check:
	@for f in $(SCRIPTS); do zsh -n "$$f"; done
	./tools/sync_version.sh --check
	./tools/sync_engine_resources.sh --check
	./tools/generate_checksums.sh --check

## Run Bats shell test suite
test-shell:
	bats tests/

## Run SwiftPM unit test suite
test-swift:
	swift test --package-path GuideApp

## Run SwiftLint over GuideApp
lint:
	swiftlint lint --config .swiftlint.yml GuideApp

## Full pre-release verification
release-check: check lint test-shell test-swift
