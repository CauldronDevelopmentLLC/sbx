# Security model

What sbx protects against, how each layer works and where its limits are.
[How sbx works](how-it-works.md) describes the pieces this page refers to.

## Scope

sbx aims to stop a sandboxed program from gaining access its rules do not
grant, e.g.:

- Reading or writing host files which are not bound.
- Reaching networks or host services blocked by `isolated` networking.
- Reading other applications' input, windows or clipboard, or injecting
  input, through `sbx-x11`.
- Using D-Bus or portals beyond what `sbx-portal` allows.
- Escaping the namespaces, seccomp filter or other restrictions sbx sets up,
  including via `sbx enter`.
- Running code in `sbx`, `sbx-portal` or `sbx-x11`.

It does not stop:

- Use of anything you grant, by rules or on request, e.g. sending what it can
  read to the internet, or access granted by rules such as `x11-trusted`,
  `host-net` or `audio`.
- Harm from files a sandbox writes, which are untrusted wherever else they are
  used.
- Bugs in the kernel, drivers, X server, Wayland compositors or other software
  sbx relies on.
- The limitations documented on this page, see *Limitations*.

To report a vulnerability, use the *Report a vulnerability* button in the
repository's *Security* tab, not a public issue.  Include the sbx commit, the
sandbox's rules and the steps to reproduce.  Report bugs in software sbx
relies on upstream, and to sbx too if it could mitigate them.  Fixes go to the
latest version only.

## Namespaces

Each sandbox is a set of Linux namespaces made with
[bubblewrap](https://github.com/containers/bubblewrap): its own mounts, with
only the paths its rules bind, its own process IDs and its own network.  It
runs as your user, without capabilities or the ability to gain privileges.
The layers below add to this.

## Syscall filter

Every sandbox runs under a seccomp filter which blocks kernel interfaces
rarely needed by applications but often used by kernel exploits.  It blocks
these groups:

- `sockets` - Socket families other than `AF_UNIX`, `AF_INET`, `AF_INET6`
  and `AF_NETLINK`, e.g. `AF_ALG`.
- `io-uring` - `io_uring_setup`, `io_uring_enter`, `io_uring_register`.
- `keyring` - `keyctl`, `add_key`, `request_key`.
- `userns` - Creating user namespaces.  `clone3` is blocked too, so programs
  fall back to `clone`, whose flags the filter can check.  Chromium, Electron
  and other programs with their own sandbox need the `userns` rule.

[`allow-syscalls`](#action-allow-syscalls) unblocks a group.  Always blocked
are terminal input injection, the `TIOCSTI` and `TIOCLINUX` ioctls, which
kill the process, and non-native syscalls, e.g. from 32-bit binaries.
`sbx enter` applies the same filter.

## Network

Each sandbox gets its own network namespace with internet access through
`pasta`.  Policy rules in the namespace block private, shared, link-local and
multicast ranges, IPv4 and IPv6, and the host's own addresses.  So a sandbox
cannot reach the LAN, VPNs, services on the host or the host's abstract Unix
sockets.  DNS goes to the host's resolver through `pasta`.  The host's
firewall is not involved.

Rules which relax this:

- `host-net` - Share the host's network, including local networks, services
  on the host and its abstract Unix sockets, e.g. X11's.
- `cups` - The host's CUPS, via its socket and on `localhost:631`.

:::{warning}
Over its socket CUPS knows the sandbox's user without a password, so for
members of `lpadmin` a sandbox with `cups` may change CUPS's settings.
:::

`no-net` gives loopback only.  [`allow-net`](#action-allow-net) unblocks
ranges or single TCP ports, e.g. a VPN's subnet, but not the host's
addresses.

[`host-port`](#action-host-port) forwards ports on the sandbox's `localhost`
to the host's, so it can reach services listening there on those ports.

[`listen-port`](#action-listen-port) exposes ports of the sandbox on the
host's `127.0.0.1`, where anything on the host, including other sandboxes with
`host-port`, can connect to them.  Connections arrive on the sandbox's
loopback, so servers bound to `127.0.0.1` receive them and see them as local.

[Containers](../guides/containers.md) each have their own network, including
loopback and abstract Unix sockets.  They reach each other only on the ports
given by `link`, through a relay in sbx which runs on the host.

The [`proxy`](#action-proxy) action allows its proxies, only on their port,
see the `proxy` rule and [Local rules](configuration.md#local-rules).  A proxy
on the host's loopback is forwarded as with `host-port`.  Hostnames are
resolved when the sandbox starts.

## D-Bus and portals

Sandboxes never connect to the host's session bus.  With the
[`portal`](#action-portal) or [`dbus-forward`](#action-dbus-forward)
actions, sbx gives a sandbox a private bus, served by `sbx-portal`, with:

- `file-chooser` - Files are chosen in the host's dialog and only those are
  exposed, via the host's document portal.
- `open-uri` - `http`, `https`, `mailto` and `magnet` links open in the
  host's default application, also those opened with `xdg-open`.  Files open
  only after the user picks an application.  Executables are refused.
- `print` - Printing via the host's print dialog.  Browsers' own print
  previews need CUPS, see the `cups` rule, otherwise use their system dialog,
  e.g. Chrome's Ctrl+Shift+P or Firefox's `print.prefer_system_dialog`.
- `settings`, `network-monitor`, `proxy-resolver` - Forwarded to the host's
  portal.
- `dbus-forward` names - Forwarded to the host's bus, or only calls of the
  listed methods and no signals, e.g. `screensaver`'s `Inhibit` and
  `UnInhibit`.

Nothing else is available and the bus cannot start services.  Dialogs use the
host's portal backend, e.g. `xdg-desktop-portal-gtk`.

sbx does not pretend to be Flatpak, i.e. there is no `/.flatpak-info`,
because libraries then expect other Flatpak tools.  The `dbus` rule sets
environment variables which make GTK, GLib and Qt use portals.  Some
applications need their own setting, e.g. Firefox's
`widget.use-xdg-desktop-portal.file-picker`.

All instances of a sandbox share one bus, so single instance applications
work.  It stops after the last instance exits, so configuration changes apply
once all instances have exited.  The bus and `portal.log` are in
`$XDG_RUNTIME_DIR/sbx/<sandbox>/`.  Without `XDG_RUNTIME_DIR`, e.g. in a
system service, sbx keeps its state in `/run/sbx/<uid>` and D-Bus and X11 are
unavailable.

## Display

### X11

There are three levels of access:

- `x11`, filtered - Clients connect to `sbx-x11`, a proxy which forwards
  their requests with the host's credentials but drops those which read or
  inject other clients' input or read their windows.
- `x11-untrusted` - The X server's SECURITY extension restricts clients.
  Each run gets a new cookie, revoked after the sandbox's last process exits.
- `x11-trusted` - Full access, also with a per run cookie.

|                                        | `x11`   | untrusted | trusted |
|----------------------------------------|---------|-----------|---------|
| Read keystrokes or inject input        | blocked | blocked   | yes     |
| Capture other windows or the screen    | mostly  | blocked   | yes     |
| GPU rendering, MIT-SHM, themed cursors | yes     | no        | yes     |
| Paste from host                        | yes     | yes       | yes     |
| Copy to host                           | yes     | no        | yes     |
| Read the clipboard without pasting     | blocked | yes       | yes     |
| Read other windows' titles             | blocked | yes       | yes     |

:::{warning}
`x11-trusted` lets the sandbox read and inject input to every application on
the display, including keystrokes typed in terminals outside it.
:::

`sbx-x11` hides extensions it does not know, including RECORD and XTEST,
zeroes `QueryKeymap` and XKB keycodes, and blocks key event selection, grabs
and synthetic input on other clients' windows, and reads of other clients'
drawables via core requests, MIT-SHM, RENDER, Composite, DAMAGE, DBE, DRI3
and GLX.  It also:

- Allows reading a selection owned outside the sandbox for 2 seconds after a
  paste action in a focused sandbox window, and only from the owner at the
  first read.  CLIPBOARD: `Ctrl+V`, `Ctrl+Shift+V`, `Shift+Insert`, left or
  right click.  PRIMARY: middle click, `Shift+Insert`.  Dropping from the
  host allows reading the dragged data.
- Allows keyboard grabs only while a sandbox window has the focus and drops
  key events while it does not, so a grab cannot capture keys typed
  elsewhere, only swallow them.
- Allows reading only listed properties of other clients' windows, e.g.
  `WM_STATE` for drag and drop, and of the root window, e.g. the window
  manager's settings.  Titles, class, command line, PID, icons, workspace
  names and data pasted in host applications are hidden.  The active window
  and window lists show only the sandbox's windows.
- Denies requests it does not know.  Each core request and each request of an
  allowed extension is passed, checked or denied.  GLX and `NV-GLX` requests
  are not listed, GLX is checked by drawable.
- Blocks changes to other clients' windows and resources: mapping, moving,
  destroying, reparenting, drawing on them, creating windows inside them,
  freeing or changing their pixmaps, GCs, fonts, colormaps or cursors, their
  properties, except to answer a paste from the sandbox, and synthetic events
  other than selection, drag and drop and embedding messages.
- Blocks server wide changes: keyboard and pointer mappings and settings, XKB
  keymaps and controls, XInput devices, font path, access control, screen
  configuration, `GrabServer` and `KillClient` of other clients.
  [`x11-allow`](#action-x11-allow) allows keyboard and pointer settings and
  the screen saver's.
- Allows setting the focus, taking CLIPBOARD or PRIMARY and pointer warps only
  while a sandbox window has the focus or within 2 seconds of user input in
  the sandbox, drag messages only while a button pressed in the sandbox is
  held, and never taking manager selections, e.g. the window manager's.

:::{warning}
Filtering has limits:

- With `PointerRoot` focus, e.g. some focus follows mouse setups, key events
  are not checked.
- Without a compositing manager, a client can read the screen's contents
  under its own windows where they are unpainted or overlapped.
- Vendor extensions such as NVIDIA's `NV-GLX` are passed unfiltered.
- Whether the user is active stays visible, e.g. through the pointer's
  position.
- A client sees other windows appear and may draw its own over them, e.g.
  over sbx's dialogs to disguise what they ask.

X11 shares one server between all clients, so filtering it can only approach
the isolation of Wayland.
:::

With `-v`, denials and hidden properties are logged to
`$XDG_RUNTIME_DIR/sbx/<sandbox>/x11.log`, e.g. to find a property an
application needs.

The proxy adds latency to every round trip, about 20 µs when idle and more
when the X server is busy between requests.  Applications which wait for the
server after each drawing operation slow down most, e.g. x11perf's
`PutImage` and `ShmPutImage` run at about a quarter of the direct rate.  GPU
rendered applications, which send little X traffic, are hardly affected.

:::{warning}
If the X server grants access by user, which Debian does by default, any
sandbox which reaches its socket gets trusted access, since sandboxes run as
your user.  `x11-untrusted` binds the socket and `host-net` exposes its
abstract socket, so sbx warns in these cases.
:::

To remove the grant, once `xauth list "$DISPLAY"` shows a cookie:

```sh
sudo dpkg-divert --local --rename --add \
  --divert /etc/X11/Xsession.d/35x11-common_xhost-local.disabled \
  /etc/X11/Xsession.d/35x11-common_xhost-local
xhost -si:localuser:$USER
```

### Wayland

Wayland clients cannot see each other's input, windows or clipboard and
render on the GPU.

:::{warning}
wlroots compositors such as Sway offer every client privileged protocols,
e.g. `virtual-keyboard` (input injection), `wlr-screencopy` (screen capture),
`wlr-data-control` (clipboard) and `foreign-toplevel` (window list).  The
`wayland` rule binds the compositor's socket unfiltered, so sandboxes get
these.  Filtering needs a `security-context-v1` socket per sandbox, which is
not implemented yet.
:::

X11 applications under Xwayland share one X server, see *X11*.

## SSH agent

The [`ssh-agent`](#action-ssh-agent) action offers a sandbox the keys it lists
from the host's ssh-agent, through `sbx-broker`.  The sandbox may list and
sign with those, but not add, remove or lock keys or use other extensions.  It
never sees other keys, and sign requests for them are refused without asking.

Each signature needs approval in a dialog, see *Dialogs*, which names the
sandbox, the key and, if known, the server.  The server is named only if the
host's agent verified the session it is for and its key is in `known_hosts`,
not hashed.  *Allow all for N* and *Deny for N* cover every key on offer and
every server until the time is up.

:::{warning}
An approved signature lets the sandbox log in and do anything the key allows
on that server.
:::

See [SSH keys](../guides/ssh-agent.md) for how to set it up.

## Requests

With the [`request`](#action-request) action, a sandbox may ask for more
access, e.g. a path or a port, within the limits it gives, see
[Grants and requests](../guides/grants.md).  It asks on a Unix socket of its
own, so `sbx-broker` knows which sandbox asks.  Requests beyond the limits,
or for what is never granted, are refused without asking, so with
`request: all` the dialog is the check.  Others need approval in a dialog,
see *Dialogs*, which shows what was checked, e.g. the resolved path,
read-only or read-write, and last, as the sandbox's, its reason.

Never granted, whatever `request` says, are sbx's config and data,
`$XDG_RUNTIME_DIR`, `/proc`, `/sys`, `~/.ssh`, `~/.gnupg`, shell startup
files, `~/.config/autostart`, `~/.config/systemd`, container engine sockets,
`/dev/uinput`, `/dev/mem`, `/dev/tty*` and the like, and any path containing
one of them, e.g. `~`.  Paths are resolved, symlinks included, before they
are checked and bound.

A grant is added to the sandbox's grants file, out of every sandbox's reach,
and applies at once.  A request granted before is granted without asking.

How grants are applied while the sandbox runs:

- `allow-net` adds an `ip rule` in the sandbox's, or container's, own
  network, after those blocking the host's addresses.  It is run in the user
  namespace owning that network, which sbx created and the sandbox has no
  privileges in.
- `sbx-broker` relays granted ports itself, as pasta does those configured:
  `host-port` listens on the sandbox's `localhost`, with sockets made there by
  a process joined to that user namespace and not dumpable, `listen-port` on
  the host's `127.0.0.1`.
- To bind live, `sbx-broker` forks a process which joins the user namespace
  owning the sandbox's mounts, as its owner, so without privileges.  It is not
  dumpable, so the sandbox cannot ptrace it, never joins its PID namespace and
  mounts only if the path is still the file checked, by device and inode.

:::{warning}
Granting is your decision.  Read-write access to a directory whose files the
host executes or trusts, e.g. a project's build scripts or git hooks, lets the
sandbox run code outside it.  `sbx grant list` shows what was granted.
:::

## Dialogs

`sbx-broker` runs one per run of a sandbox or container, outside it, and asks
on the host's display.  One dialog is shown at a time and stays until
answered, so the request waits for it.  *Deny* also refuses requests waiting
for the dialog.  Its buttons work only a second after it appears, so a click
or key timed by the sandbox cannot answer it, and it is hidden from
accessibility.

With `x11: trusted` the sandbox could answer it, so everything is refused, as
it is without a display.  `broker.log` is in `$XDG_RUNTIME_DIR/sbx/<sandbox>/`.

:::{warning}
Any sandbox with X11 access can still draw over the dialog, see *X11*, so on
X11 its text is only as trustworthy as those sandboxes.
:::

## Limitations

:::{warning}
- Files a sandbox writes are untrusted wherever else they are used.
- Sandboxes share the host's kernel.  A kernel or driver bug can be a way
  out, see also `userns` and `gpu`.
- `sbx-x11`, `sbx-portal` and `sbx-broker` run on the host, unsandboxed, and
  parse requests from sandboxes.
- The network is filtered by address, not hostname.  A VPN which routes
  public addresses is reachable.
- `audio` includes the microphone.
- `accessibility` lets a sandbox read text from other applications.
- `gpu` exposes the GPU driver's kernel interface.
- `gamepad` exposes all input devices the user can read, normally only game
  controllers, but keyboards too for members of the `input` group.
:::
