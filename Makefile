PREFIX   ?= /usr/local
BIN      := $(DESTDIR)$(PREFIX)/bin
LIB      := $(DESTDIR)$(PREFIX)/lib/sbx
BASH     := $(DESTDIR)$(PREFIX)/share/bash-completion/completions
FISH     := $(DESTDIR)$(PREFIX)/share/fish/vendor_completions.d
TMPFILES := $(DESTDIR)$(PREFIX)/lib/tmpfiles.d
PROGRAMS := sbx sbx-portal sbx-x11 sbx-broker sbx-probe
SPHINX   ?= sphinx-build # pip install -r docs/requirements.txt
VERSION  := $(shell sed -n "s/^VERSION = '\(.*\)'.*/\1/p" sbx)
DEB      := sbx_$(VERSION)_all.deb

install: root
	install -d $(BIN) $(LIB) $(BASH) $(FISH) $(TMPFILES)
	install -m 755 $(PROGRAMS) $(BIN)
	install -m 644 app.sh $(LIB)
	cp -R templates images $(LIB)
	chmod -R u+w,go-w,a+rX $(LIB)/templates $(LIB)/images
	install -m 644 completions/sbx.completion $(BASH)/sbx
	install -m 644 completions/sbx.fish $(FISH)/sbx.fish
	install -m 644 sbx.tmpfiles $(TMPFILES)/sbx.conf
	[ -n "$(DESTDIR)" ] || systemd-tmpfiles --create $(TMPFILES)/sbx.conf

uninstall: root
	rm -f $(addprefix $(BIN)/,$(PROGRAMS)) $(BASH)/sbx $(FISH)/sbx.fish \
	  $(TMPFILES)/sbx.conf
	rm -rf $(LIB)

root:
	@[ -n "$(DESTDIR)" ] || [ "$$(id -u)" = 0 ] || \
	  { echo 'Run as root, e.g. "sudo make install"' >&2; exit 1; }

check:
	tests/sbx-x11
	tests/sbx-limits
	tests/sbx-containers
	tests/sbx-update
	tests/sbx-ssh
	tests/sbx-paths
	tests/sbx-grants
	tests/sbx-probe

docs:
	$(SPHINX) -W --keep-going -n -b html docs docs/_build/html

deb:
	rm -rf build/deb
	$(MAKE) install DESTDIR=build/deb PREFIX=/usr
	install -d build/deb/DEBIAN
	sed 's/@VERSION@/$(VERSION)/' deb/control > build/deb/DEBIAN/control
	install -m 755 deb/postinst build/deb/DEBIAN
	dpkg-deb --root-owner-group --build build/deb $(DEB)

version:
	@echo $(VERSION)

.PHONY: install uninstall root check docs deb version
