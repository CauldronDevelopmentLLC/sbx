# Browsers and desktop apps

This page runs browsers, editors, games and other desktop apps in sandboxes,
from the templates shipped with sbx or from your distribution's packages, and
gives them the devices and desktop services they need.

## From a template

```sh
sbx create brave -t brave
sbx run brave
```

The first run downloads and verifies Brave, then starts it.  Sandboxes made
from the same template share one read-only install of the program, an image
in `~/.local/share/sbx/images`.  Each has its own home, so its own profile,
extensions and logins.  [update](#cli-update) updates the program:

```sh
sbx update brave
```

See [Images and updates](images.md) for how installs and updates work.

The templates shipped with sbx:

| Template | Program | Notes |
|---|---|---|
| `brave` | Brave | The `browser` rule. |
| `floorp` | Floorp, based on Firefox | The `browser` and `firefox` rules. |
| `vscode` | Visual Studio Code | Extensions are per sandbox. |
| `zed` | Zed | Extensions and language servers are per sandbox. |
| `claude-desktop` | Claude Desktop | No file chooser, it sees only the sandbox's files. |
| `mindustry` | The game [Mindustry](https://mindustrygame.github.io) | Runs with the host's Java 17 or later. |
| `claude-code` | Claude Code | See [AI agents](agents.md). |
| `default` | `bash` | Used by `sbx create` without `-t` or `-r`. |

`global` holds the rules the others build on.  Templates in
`~/.config/sbx/templates` replace those installed with sbx of the same name.
`-t` also takes a path to a template, e.g. `-t ./myapp.yml`.

`vscode`, `zed` and `claude-desktop` keep their projects in the sandbox's
home.  To work on the directory you run them from, add the `cwd` rule with
[edit](#cli-edit):

```yaml
imports:
  - vscode
use: [cwd]
```

`vscode` and `zed` set [die-with-parent](#action-die-with-parent) to `false`,
since their command returns once the window opens.  `zed` also uses the
`userns` rule, so Zed's agent can run commands in its own bwrap sandbox.

Log in once in `claude-desktop`, the credentials stay in the sandbox's home.

## From your distribution

Programs installed on the host are in `/usr/bin`, which every sandbox sees
read-only.  Give the command and the rules:

```sh
sbx create firefox -r browser -r firefox -r private-home firefox
sbx run firefox
```

The same works for e.g. `chromium`, without the `firefox` rule.  `browser`
gives a web browser the display, GPU, audio including the microphone,
cameras, CUPS, `~/Downloads` and the user namespaces it needs for its own
sandbox.  `firefox` enables Wayland in Firefox when `WAYLAND_DISPLAY` is set.

Firefox based browsers, e.g. Floorp, keep a default profile per install path.
After copying a home from another install, choose its profile once:

```sh
sbx run floorp -- --ProfileManager
```

## Rules for desktop apps

Add rules to a sandbox's [use](#key-use) for what the app needs.  `sbx
list-rules` describes each.

| Rule | Gives |
|---|---|
| `gui` | `common`, `x11`, `wayland` and `dbus`: what most desktop apps need. |
| `gpu` | The GPU, including NVIDIA's devices. |
| `audio` | PulseAudio or PipeWire, including the microphone. |
| `video` | Cameras. |
| `gamepad` | Game controllers. |
| `usb` | USB devices. |
| `downloads` | `~/Downloads`, read-write. |
| `cups` | The host's CUPS, for printing. |
| `userns` | User namespaces, for Chromium, Electron apps and others which run their own sandbox. |
| `screensaver` | Keeping the screen saver off, e.g. while playing video. |
| `accessibility` | The accessibility bus, which lets it read text from and trigger actions in other apps. |
| `transmission` | The Transmission bittorrent client's D-Bus service. |

E.g. a game with the jar in the sandbox's home:

```yaml
imports: [global]
use: [gui, gpu, audio, private-home]
command: [java, -jar, Mindustry.jar]
```

:::{warning}
Some rules give more than their name suggests.  `audio` includes the
microphone.  `gpu` exposes the GPU driver's kernel interface.  `gamepad`
exposes all input devices you can read, which includes keyboards if you are
in the `input` group.  `accessibility` lets the sandbox read text from other
applications.  `cups`, part of `browser`, lets it change CUPS's settings if
you are in the `lpadmin` group.  See [Security](../concepts/security.md).
:::

## The display

`gui` gives filtered X11 access through `sbx-x11`, and Wayland if
`WAYLAND_DISPLAY` is set.  There are three levels of X11 access, each a rule:

| Rule | Access |
|---|---|
| `x11` | Filtered by `sbx-x11`: the app cannot read or inject other applications' input or read their windows.  GPU rendering works. |
| `x11-untrusted` | Restricted by the X server's SECURITY extension.  No GPU rendering, themed cursors or copy to the host. |
| `x11-trusted` | Full access, including reading and injecting keystrokes in every application on the display. |

If several are used, the most permissive wins, so adding `x11-untrusted` to
`gui` has no effect.  Use its parts instead:

```yaml
use: [common, x11-untrusted, wayland, dbus]
```

:::{warning}
Avoid `x11-trusted`.  The sandbox could then log your keystrokes in other
windows, including terminals outside it.
:::

With filtered X11, an app cannot change server wide settings, which persist
after it exits.  [x11-allow](#action-x11-allow) allows some, e.g. for a game
which turns off key repeat while playing:

```yaml
rules:
  _local:
    - x11-allow: keyboard-control
```

If an app misbehaves under `sbx-x11`, run it with `-v`, which logs denied
requests and hidden properties to `$XDG_RUNTIME_DIR/sbx/<sandbox>/x11.log`:

```sh
sbx -v run brave
```

The `wayland` rule binds the compositor's socket unfiltered.  Wayland keeps
clients apart, but wlroots compositors, e.g. Sway, offer every client
protocols for input injection, screen capture and the clipboard.  See
[Security](../concepts/security.md) for what each mode protects.

## Files, links and printing

The `dbus` rule, part of `gui`, gives the sandbox a private D-Bus with sbx's
desktop portals:

- **Files**: the app's file dialog is the host's.  Only the files you choose
  there are shared with the sandbox.
- **Links**: `http`, `https`, `mailto` and `magnet` links, also those opened
  with `xdg-open`, open in the host's default application.  Files open only
  after you choose the application.  Executables are refused.
- **Printing**: through the host's print dialog.

The dialogs are the host's portal backend's, e.g. `xdg-desktop-portal-gtk`.

GTK, GLib and Qt apps use the portals.  Some apps need their own setting, e.g.
Firefox's `widget.use-xdg-desktop-portal.file-picker`.  Browsers' own print
previews need CUPS, which `browser` includes.  Without it, use their system
dialog, e.g. Chrome's Ctrl+Shift+P or Firefox's `print.prefer_system_dialog`.

[portal](#action-portal) turns portals on or off.  E.g. `claude-desktop`
removes the file chooser, so the app sees only the sandbox's files:

```yaml
- portal: [-file-chooser]
```

## D-Bus services

A sandbox never connects to the host's session bus.  To let it reach a host
service, forward its name with [dbus-forward](#action-dbus-forward),
optionally only some methods:

```yaml
rules:
  _local:
    - dbus-forward:
        name: org.freedesktop.ScreenSaver
        methods: [Inhibit, UnInhibit]
```

This is the `screensaver` rule.  A forwarded name gives the sandbox whatever
that service allows, so forward only what the app needs.

All instances of a sandbox share one bus, so single instance apps work.  It
stops after the last instance exits, so changes to portals and forwards apply
once all instances have exited.  The bus's log is
`$XDG_RUNTIME_DIR/sbx/<sandbox>/portal.log`.
