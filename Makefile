PREFIX   ?= /usr/local
BIN      := $(DESTDIR)$(PREFIX)/bin
LIB      := $(DESTDIR)$(PREFIX)/lib/sbx
BASH     := $(DESTDIR)$(PREFIX)/share/bash-completion/completions
FISH     := $(DESTDIR)$(PREFIX)/share/fish/vendor_completions.d
TMPFILES := $(DESTDIR)$(PREFIX)/lib/tmpfiles.d
PROGRAMS := sbx sbx-portal sbx-x11 sbx-broker
SPHINX   ?= sphinx-build # pip install -r docs/requirements.txt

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
	@[ "$$(id -u)" = 0 ] || { echo 'Run as root, e.g. "sudo make install"' >&2; \
	  exit 1; }

check:
	tests/sbx-x11
	tests/sbx-limits
	tests/sbx-containers
	tests/sbx-update
	tests/sbx-ssh
	tests/sbx-paths
	tests/sbx-grants

docs:
	$(SPHINX) -W --keep-going -n -b html docs docs/_build/html

.PHONY: install uninstall root check docs
