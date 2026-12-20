# Variables

How configs reference variables, the variables sbx sets and those it reads.

## Expansion

Strings in configs may reference variables in sbx's environment, `$NAME` or
`${NAME}`.  References to unset variables are left as they are.  `~` is the
host's home in host paths, e.g. [`bind`](#action-bind)'s `path`, and the
sandbox's `HOME` in paths in the sandbox, e.g. `dst`, see
[Actions](actions.md).

sbx's environment includes the variables below which sbx sets.  Hooks see
them, see [Hooks](config.md#hooks), but they are not passed to the sandbox
unless set with [`env`](#action-env).  `common` passes `SANDBOX`.

```yaml
- bind: {path: $SANDBOX_HOME, dst: /sandbox-data, try: true}
- env: {debian_chroot: $SANDBOX}
```

## Set by sbx

(var-app-name)=
### `APP_NAME`

The sandbox's application ID, `org.sbx.<sandbox>`, or
`org.sbx.<sandbox>.<container>`, used by its portals.

(var-home-image)=
### `HOME_IMAGE`

The config's [`home`](#key-home), `skel` by default.  Set by `sbx run`,
before the `pre-hook`.

(var-sandbox)=
### `SANDBOX`

The sandbox's name, `<sandbox>/<container>` in a container, `image/<image>`
in an `update-hook`'s sandbox.

(var-sandbox-base)=
### `SANDBOX_BASE`

The sandbox's home, which holds its containers' homes.  The same as
`SANDBOX_HOME`, except in a container.

(var-sandbox-cmd)=
### `SANDBOX_CMD`

The command, its words expanded and shell quoted.  Set by `sbx run`, after
the `pre-hook`, so rules and the `post-hook` see it.

(var-sandbox-config)=
### `SANDBOX_CONFIG`

The sandbox's `config.yml`, `~/.config/sbx/containers/<sandbox>/config.yml`.

(var-sandbox-exe)=
### `SANDBOX_EXE`

The command's first word, expanded.  Set with `SANDBOX_CMD`.

(var-sandbox-exit-code)=
### `SANDBOX_EXIT_CODE`

The command's exit code, in the `post-hook` only.

(var-sandbox-home)=
### `SANDBOX_HOME`

The sandbox's home on the host, `~/.local/share/sbx/containers/<sandbox>`, or
`$SANDBOX_BASE/<container>` in a container.  The `private-home` rule binds it
at `$HOME`.

(var-sandbox-root)=
### `SANDBOX_ROOT`

The directory of sandboxes' configs, `~/.config/sbx/containers`.

(var-sbx-images)=
### `SBX_IMAGES`

Where images are installed, `~/.local/share/sbx/images`.

(var-sbx-lib)=
### `SBX_LIB`

Where sbx's templates, images and `app.sh` are installed, e.g.
`/usr/local/lib/sbx`, or, run from a checkout, the checkout.

(var-sbx-root-pid)=
### `SBX_ROOT_PID`

The PID of the `sbx run` running the sandbox.  `sbx ps` and `sbx enter` find
sandboxes by it, in `bwrap`'s environment.

(var-update-dir)=
### `UPDATE_DIR`

The directory of the image definition whose `update-hook` runs, for its
rules.  The `update` rule binds it.  See
[Image definitions](config.md#image-definitions).

## In the sandbox

sbx sets these in the sandbox when needed.  Rules set others with `env`,
e.g. `data-home` sets `SANDBOX_DATA`.

(var-dbus-session-bus-address)=
### `DBUS_SESSION_BUS_ADDRESS`

The sandbox's private bus, with [`portal`](#action-portal) or
[`dbus-forward`](#action-dbus-forward).

(var-display)=
### `DISPLAY`

On the host, the X display [`x11`](#action-x11) gives access to.  In the
sandbox, the display it reaches, through `sbx-x11` with `x11: filtered`.

(var-sbx-help)=
### `SBX_HELP`

With [`request`](#action-request), how to ask for more access, for agents
which do not know sbx:

    To ask the user for more access: curl --unix-socket <socket> http://sbx/

(var-sbx-request)=
### `SBX_REQUEST`

With [`request`](#action-request), the socket to ask for grants on, see
[Request API](#request-api).

(var-ssh-auth-sock)=
### `SSH_AUTH_SOCK`

On the host, the ssh-agent [`ssh-agent`](#action-ssh-agent) offers keys of.
In the sandbox, `sbx-broker`'s socket, `$XDG_RUNTIME_DIR/ssh-agent`.

(var-xauthority)=
### `XAUTHORITY`

With `x11: untrusted` or `trusted`, the sandbox's cookie for the display.

## Read by sbx

(var-editor)=
### `EDITOR`

The editor of [`sbx edit`](#cli-edit) and [`sbx grant edit`](#cli-grant-edit),
`vi` by default.

(var-home)=
### `HOME`

The host's home, `~` in host paths.

(var-http-proxy)=
### `http_proxy`

`http_proxy`, `https_proxy`, `ftp_proxy`, `all_proxy` and `no_proxy`, and
their upper case forms, are copied by `proxy: true`, see
[`proxy`](#action-proxy).

(var-sbx-cgroup-parent)=
### `SBX_CGROUP_PARENT`

The cgroup to create runs' cgroups in, if `sbx run --cgroup-parent` is not
given, see [`limits`](#action-limits).

(var-wayland-display)=
### `WAYLAND_DISPLAY`

The `wayland` rule binds its socket.  With it or `DISPLAY`, `sbx-broker` can
show dialogs.

(var-xdg-config-home)=
### `XDG_CONFIG_HOME`

Where configs are, `~/.config` by default, see [Files](config.md#files).

(var-xdg-data-home)=
### `XDG_DATA_HOME`

Where homes, images and grants are, `~/.local/share` by default.

(var-xdg-runtime-dir)=
### `XDG_RUNTIME_DIR`

Where running sandboxes' state, sockets and logs are, in `sbx/<sandbox>/`.
D-Bus, portals and X11 need it.  Without it, e.g. in a system service, sbx
keeps its state in `/run/sbx/<uid>`.  `common` mounts a private `tmpfs` on it
in the sandbox.
