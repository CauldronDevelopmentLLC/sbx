# Compared to other tools

How sbx differs from other ways to contain software on Linux, and when another
tool fits better.  Claims about other tools are kept to their documented
defaults and may lag their latest versions.

## Summary

| | sbx | Firejail | bubblejail | Flatpak | Docker, Podman | sandbox-runtime |
|---|---|---|---|---|---|---|
| Privileges | User namespaces | Setuid root | User namespaces | User namespaces | Root daemon, or rootless | User namespaces |
| Built for | Any app or agent | Desktop apps | Desktop apps | Distributing desktop apps | Services, dev environments | AI agents' commands |
| Home | Private per sandbox | Real home, with files hidden by profile | Private per instance | Private per app, plus what the app asks for | Only what you mount | Real home, with paths you deny hidden |
| Network | Internet only, LAN and host blocked | Host's, or a separate one via a host interface | Host's, or a separate one | Host's | NAT, LAN reachable | Through a proxy, by domain |
| X11 | Filtered proxy | Unfiltered, or a nested server | Unfiltered | Unfiltered | Not built in | Not built in |
| More access while running | On request, with your approval | No | No | No | No | No |

## Firejail

[Firejail](https://github.com/netblue30/firejail) ships profiles for many
desktop applications and is the most widely packaged of these tools.

- It is setuid root, so a bug in it can give root to any local user.  This is
  the main criticism of it, see
  [this discussion](https://github.com/netblue30/firejail/discussions/4601)
  and e.g. [CVE-2016-10122](https://security.archlinux.org/CVE-2016-10122).
  sbx needs no privileges beyond what bubblewrap uses.
- Its profiles mostly hide sensitive files in the real home.  sbx starts from
  an empty private home and binds only what a rule names.
- Its X11 isolation runs the app on a nested X server, Xpra or Xephyr.  sbx's
  `sbx-x11` filters the real X server's protocol, so windows behave normally.

Use Firejail if you want a ready profile for an app and accept a setuid
binary.

## bubblejail

[bubblejail](https://github.com/igo95862/bubblejail) is also built on
bubblewrap, with a private home per instance and permissions as *services*,
e.g. `x11`, `wayland` or `network`, set in TOML or a GUI
([Arch wiki](https://wiki.archlinux.org/title/Bubblejail)).

- Its `x11` service gives the X server unfiltered, so an app can read input
  and capture other windows.  sbx filters X11 through `sbx-x11`.
- sbx also has isolated networking which blocks the LAN by default, live
  grants, an ssh-agent which offers only chosen keys, resource limits and
  several containers per sandbox.

Use bubblejail if you want a GUI to configure sandboxes and your apps use
Wayland.

## Flatpak

[Flatpak](https://flatpak.org/) distributes and updates desktop applications,
each with a runtime, and sandboxes them with bubblewrap and portals.

- Each app's manifest sets its permissions, chosen by its packager.  Many
  request broad ones, e.g. the whole home or the X11 socket.  In sbx you choose
  the rules.
- Network access is all or nothing: an app with it shares the host's network,
  including the LAN and services on `localhost`.
- It runs only apps packaged for it.  sbx runs any program, including tools
  installed with `npm`, `pip` or a distribution's packages.

[Flatseal](https://github.com/tchx84/Flatseal) and `flatpak override`
restrict an app further.

## Docker, Podman and devcontainers

Containers package services with their dependencies as OCI images.  They are
the standard for deploying software, and
[devcontainers](https://containers.dev/) use them for development
environments.

- Docker's daemon runs as root, and members of the `docker` group control it,
  i.e. have root.  Podman and rootless Docker avoid this.
- An image is a whole distribution to build, update and store.  sbx binds the
  host's system read-only, so the tools you have installed are there.
- Containers reach the LAN through NAT by default.
- Desktop apps need the X11 or Wayland socket bound unfiltered, plus D-Bus,
  audio and devices set up by hand.

Use containers to deploy services or when a project needs a different
distribution.  sbx's [containers](../guides/containers.md) are for running
several of your own sandboxes together, e.g. a server and a browser to test
it.

## Anthropic sandbox-runtime

[sandbox-runtime](https://github.com/anthropic-experimental/sandbox-runtime)
restricts the commands an AI agent runs.  Claude Code's
[sandboxing](https://code.claude.com/docs/en/sandboxing) uses it.  On Linux
it uses bubblewrap, and sends network traffic through a proxy on the host,
which allows or denies it by domain.  It is a research preview and also runs
on macOS.

- Claude Code uses it for the commands the agent runs, not for the agent
  itself, whose own file and network tools its permission settings govern.
  sbx runs the whole agent in a sandbox.
- By default, reads are allowed everywhere except the paths you deny.  In sbx
  nothing is visible which a rule does not bind.
- It filters by domain, which sbx cannot: sbx filters by address.
- Neither needs root.  sbx also covers GUI apps, and an agent can
  [request](../guides/grants.md) more access while it runs, which you approve
  in a dialog.

## What sbx does not do

- Run on anything but Linux.
- Filter network access by hostname.
- Filter Wayland.  The `wayland` rule binds the compositor's socket
  unfiltered, see [Security model](security.md).
- Ship profiles for many apps.  It has [templates](../guides/apps.md) for a
  few and rules from which you build your own.
- Package or update apps beyond its [images](../guides/images.md).
