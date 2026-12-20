# Install

This page installs sbx, from a release's Debian package or from its source,
and prepares the X server, if you use X11.

## Requirements

sbx runs on Linux.  It needs no root privileges, daemons or container images
to run, only to install.  It needs `util-linux` 2.39 or later.

On Debian, install the dependencies with:

```sh
sudo apt-get install -y python3 python3-yaml python3-seccomp python3-gi \
  gir1.2-gtk-3.0 bubblewrap dbus-daemon xauth passt iproute2 \
  xdg-desktop-portal-gtk libglib2.0-bin curl gpg gpgv unzip xz-utils
```

Other distributions have equivalent packages.  `curl`, `gpg`, `gpgv`, `unzip`
and `xz-utils` are used by the scripts which install programs for the
templates shipped with sbx.

## Install the Debian package

On Debian 13 or later, or a distribution based on it, download
`sbx_<version>_all.deb` and `SHA256SUMS` from the latest
[release](https://github.com/cauldrondevelopmentllc/sbx/releases), check and install it, with its dependencies:

```sh
sha256sum -c --ignore-missing SHA256SUMS
sudo apt install ./sbx_<version>_all.deb
```

It installs under `/usr`, as the table below shows for `/usr/local`, and
creates `/run/sbx`.  `sbx --version` shows the version.  With the GitHub CLI,
`gh attestation verify sbx_<version>_all.deb --repo
cauldrondevelopmentllc/sbx` checks that the release's workflow built it.
`sudo apt remove sbx` removes it.

## Install from source

From a checkout of sbx, with the dependencies above:

```sh
sudo make install
```

This installs, under `/usr/local` or `$PREFIX`:

| What | Where |
|---|---|
| `sbx`, `sbx-portal`, `sbx-x11`, `sbx-broker`, `sbx-probe` | `bin` |
| Templates, including the default rules in `global`, images and `app.sh` | `lib/sbx` |
| bash completion | `share/bash-completion/completions/sbx` |
| fish completion | `share/fish/vendor_completions.d/sbx.fish` |
| A `tmpfiles.d` entry for `/run/sbx` | `lib/tmpfiles.d/sbx.conf` |

`/run/sbx` holds the state of users without `XDG_RUNTIME_DIR`, e.g. system
services.  `make install` creates it with `systemd-tmpfiles`, unless
`DESTDIR` is set.

:::{warning}
Install by copying, as `make install` does.  Never link to a checkout, which a
sandbox may be able to write.
:::

`make check` runs the tests.  `sudo make uninstall` removes sbx.

## X11

If you use X11, check whether the X server grants access by user, which
Debian does by default.  Then any sandbox which reaches its socket gets full
access, since sandboxes run as your user.  sbx warns about it when it runs a
sandbox with `x11-untrusted` or `host-net`, which reach the socket.

```sh
xhost
```

If it lists `SI:localuser:<you>`, remove the grant.  First check that `xauth
list "$DISPLAY"` shows a cookie, so clients can still connect.  On Debian:

```sh
sudo dpkg-divert --local --rename --add \
  --divert /etc/X11/Xsession.d/35x11-common_xhost-local.disabled \
  /etc/X11/Xsession.d/35x11-common_xhost-local
xhost -si:localuser:$USER
```

The first command keeps the grant from coming back at the next login, the
second removes it now.  See [Security](../concepts/security.md) for how sbx
isolates the display.

## Next

[Your first sandbox](first-sandbox.md).
