ARGS ?=
ONLY ?=
TEST_ACTION ?= test
XCODEBUILD := scripts/xcodebuild.sh
DESTINATION := -destination 'platform=macOS,arch=$(shell uname -m)'

.PHONY: build build-tests test e2e test-install test-uninstall perf-app lint strings bundle run stop demo dist notarize dmg reset-tcc icon twins clean

build:
	$(XCODEBUILD) -scheme Shot -configuration Debug $(DESTINATION) -quiet build $(ARGS)

build-tests:
	$(XCODEBUILD) -scheme Shot $(DESTINATION) build-for-testing $(ARGS)

test:
	$(XCODEBUILD) -scheme Shot $(DESTINATION) $(TEST_ACTION) $(if $(ONLY),-only-testing:'$(ONLY)') $(ARGS)

e2e:
	scripts/e2e.sh $(APP)

test-install:
	scripts/test-install.sh

test-uninstall:
	scripts/test-uninstall.sh

perf-app: bundle
	scripts/perf.sh

lint:
	scripts/lint.sh
	$(MAKE) build
	scripts/strings.sh --check

strings: build
	scripts/strings.sh

bundle:
	scripts/bundle.sh

APP_ARGS ?=
run:
	scripts/dev.sh run $(APP_ARGS)

stop:
	scripts/dev.sh stop

demo:
	scripts/demo.sh

dist: export SHOT_RELEASE = 1
dist: bundle
	ditto -c -k --keepParent build/Shot.app build/Shot.zip
	ditto -c -k --norsrc --noextattr --keepParent build/Shot.xcarchive/dSYMs build/Shot-dSYMs.zip
	@echo "Wrote build/Shot.zip and build/Shot-dSYMs.zip"

notarize:
	scripts/notarize.sh build/Shot.app
	ditto -c -k --keepParent build/Shot.app build/Shot.zip
	scripts/make-dmg.sh build/Shot.app build/Shot.dmg
	scripts/notarize.sh build/Shot.dmg

dmg:
	scripts/make-dmg.sh build/Shot.app build/Shot.dmg

reset-tcc:
	tccutil reset ScreenCapture dev.lorcan.Shot.dev

icon:
	swift scripts/make-icon.swift .

twins:
	scripts/twins.sh $(if $(V),-v)

clean:
	rm -rf build
