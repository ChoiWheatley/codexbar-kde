.PHONY: test test-js test-qml install-upstream install-plasmoid uninstall-plasmoid

QMLTESTRUNNER ?= /usr/lib/qt6/bin/qmltestrunner
PLUGIN_ID := io.github.choiwheatley.codexbar

test: test-js test-qml

test-js:
	node --test tests/*.test.mjs

test-qml:
	@tmp=$$(mktemp -d); trap 'rm -rf "$$tmp"' EXIT; \
	mkdir -p "$$tmp/config" "$$tmp/cache" "$$tmp/data"; \
	XDG_CONFIG_HOME="$$tmp/config" XDG_CACHE_HOME="$$tmp/cache" XDG_DATA_HOME="$$tmp/data" \
	QT_QPA_PLATFORM=offscreen QT_QUICK_BACKEND=software $(QMLTESTRUNNER) -input tests/qml

install-upstream:
	./scripts/install-upstream.sh

install-plasmoid:
	./scripts/install-plasmoid.sh

uninstall-plasmoid:
	kpackagetool6 -t Plasma/Applet --remove $(PLUGIN_ID)
