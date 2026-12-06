.PHONY: test test-js test-qml install-upstream install-plasmoid uninstall-plasmoid install-system

QMLTESTRUNNER ?= /usr/lib/qt6/bin/qmltestrunner
PLUGIN_ID := io.github.choiwheatley.codexbar
PREFIX    ?= $(HOME)/.local
BINDIR    ?= $(PREFIX)/bin
DATADIR   ?= $(PREFIX)/share
DESTDIR   ?=
PLASMOID_DIR := $(DATADIR)/plasma/plasmoids/$(PLUGIN_ID)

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

install-system:
	install -d "$(DESTDIR)$(PLASMOID_DIR)"
	cp -a plasmoid/package/. "$(DESTDIR)$(PLASMOID_DIR)/"
	rm -f "$(DESTDIR)$(PLASMOID_DIR)/contents/icons/providers/.gitkeep"
	install -Dm755 scripts/install-upstream.sh "$(DESTDIR)$(BINDIR)/codexbar-kde-install-upstream"
	install -Dm755 scripts/patch-openrouter-keys.py "$(DESTDIR)$(DATADIR)/codexbar-kde/patch-openrouter-keys.py"
	install -Dm644 LICENSE "$(DESTDIR)$(DATADIR)/licenses/codexbar-kde/LICENSE"
