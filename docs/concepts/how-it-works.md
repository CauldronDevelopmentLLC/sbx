# How sbx works

What happens when a sandbox runs: the namespaces, the rules which set them up,
the helpers on the host and where sbx keeps its state.

## The sandbox

A sandbox is a program run by [bubblewrap](https://github.com/containers/bubblewrap),
`bwrap`, in Linux namespaces of its own:

- **Mounts.**  The sandbox sees only the paths its rules bind, most of them
  read-only, on an empty root.  System directories such as `/usr` and `/etc`
  are bound read-only by the `common` rule.
- **Process IDs.**  With `common`, processes in the sandbox cannot see or
  signal those outside it.
- **Network.**  Its own network stack, see *Networking*.
- **User.**  It runs as your user, without capabilities and unable to gain
  privileges, e.g. through setuid programs.

sbx needs no root privileges.  It runs the command with `bash -lc`, so a login
shell's startup files in the sandbox's home are read.  A seccomp filter,
compiled by sbx when the sandbox starts, blocks kernel interfaces rarely
needed but often used by exploits, see
[Syscall filter](security.md#syscall-filter).

## A private home

A sandbox's files live in its own home, `~/.local/share/sbx/containers/<name>`
on the host.  The `private-home` rule binds it at the sandbox's `HOME`,
creating it on the first run and filling it from the home image, `/etc/skel`
by default.  `tmp-home` instead gives a home whose changes are discarded on
exit.  Your own home is not visible unless a rule binds part of it, e.g. the
`cwd` rule binds the current directory.

## Rules

A sandbox's config, `~/.config/sbx/containers/<name>/config.yml`, names the
rules to apply and the command to run.  A rule is a list of actions, and most
actions turn into `bwrap` arguments: `bind` into a bind mount, `env` into an
environment variable, `tmpfs` into a `tmpfs`.  Others configure the layers
sbx adds, e.g. `net`, `x11` or `portal`.  The `global` template defines the
rules every template builds on, see `sbx list-rules`, and
[Configuration model](configuration.md) explains how configs combine.

## A run, step by step

`sbx run <name>`:

1. Loads `~/.config/sbx/local.yml`, if any, the sandbox's config and the
   templates it imports.
2. Runs the `pre-hook`, on the host.
3. Applies the rules, then the sandbox's grants, see
   [Grants and requests](../guides/grants.md).  Images bound by a rule are
   installed first if missing.
4. Builds the seccomp filter.
5. Starts `sbx-portal` and `sbx-x11`, if the rules need them, see *Helpers*.
6. Sets up the network.
7. Starts `sbx-broker`, if the rules need it, which applies network grants.
8. Waits for `wait-port`, if set.
9. With `limits`, creates the run's cgroup, see
   [Resource limits](../guides/limits.md).
10. Runs `bwrap`, which starts the command.
11. Runs the `post-hook` when the command exits.

`sbx run` exits with the command's exit code, unless the `post-hook` fails.
A process on the host waits until every process in the sandbox has exited,
which may be after sbx, then revokes the run's X11 cookie and removes its
state.

## Helpers

Three programs run on the host, outside the sandbox, each started only when
the rules need it.  Their logs are in `$XDG_RUNTIME_DIR/sbx/<sandbox>/`.

| Helper | Started for | Runs | Log |
|---|---|---|---|
| `sbx-portal` | `portal` or `dbus-forward`, e.g. the `dbus` rule | One per sandbox, shared by its runs, until the last exits | `portal.log` |
| `sbx-x11` | `x11: filtered`, the `x11` rule | One per run | `x11.log` |
| `sbx-broker` | `ssh-agent` or `request` | One per run | `broker.log` |

- `sbx-portal` runs a private D-Bus session bus, with sbx's own
  implementation of the file chooser, open URI and print portals and only the
  names it forwards to the host.  The sandbox never connects to the host's
  bus.  See [D-Bus and portals](security.md#d-bus-and-portals).
- `sbx-x11` is an X11 proxy.  The sandbox's clients connect to it on a
  display number unused on the host.  It forwards their requests with the
  host's credentials and drops those which would read or inject other
  clients' input or read their windows.  See [X11](security.md#x11).
- `sbx-broker` offers the sandbox chosen keys of the host's ssh-agent and
  answers its requests for more access, asking you in a dialog on the host's
  display.  It also applies and revokes grants while the sandbox runs.  See
  [SSH keys](../guides/ssh-agent.md) and
  [Grants and requests](../guides/grants.md).

For `x11: untrusted` and `x11: trusted` there is no helper: sbx generates a
new X11 cookie for the run, bound into the sandbox, and revokes it when the
sandbox's last process exits.

## Networking

With `net: isolated`, the default, sbx starts a process which creates a user
namespace and a network namespace, and configures the network there before
`bwrap` starts, which then joins them.  [pasta](https://passt.top/) connects
that network to the internet through the host's, with no privileges.  It
forwards DNS to the host's resolver and the ports given by `host-port` and
`listen-port`.  `ip rule` policy rules in the namespace then block private,
shared, link-local and multicast ranges and the host's own addresses.
`allow-net` unblocks ranges or ports, but never the host's addresses.  The
host's firewall is not involved.

`net: none` gives a network namespace with loopback only.  `net: host` shares
the host's network.  See [Network](security.md#network) for what each
reaches.

## Containers

A sandbox with `containers` runs several configs together, as one, e.g. a web
app's server and a browser.  Each container is a sandbox of its own, with its
own network, mounts, processes, D-Bus, X11, portals and syscall filter, all in
one user namespace sbx creates for the sandbox.  Containers reach each other
only through `link`: a relay process in that user namespace, on the host,
listens on a linked port on one container's `localhost` and connects to the
same port on the other's.  See [Containers](../guides/containers.md).

## State

Persistent files, by default under `~/.config` and `~/.local/share`, or
`$XDG_CONFIG_HOME` and `$XDG_DATA_HOME`:

| Path | Holds |
|---|---|
| `~/.config/sbx/containers/<name>/` | Sandbox configs |
| `~/.config/sbx/templates/` | Your templates |
| `~/.config/sbx/images/` | Your image definitions |
| `~/.config/sbx/local.yml` | The machine's defaults |
| `~/.local/share/sbx/containers/<name>/` | Sandbox homes |
| `~/.local/share/sbx/images/` | Installed images |
| `~/.local/share/sbx/grants/` | Grants |

No sandbox can reach these through a grant.  Templates and images installed
with sbx are in `$SBX_LIB`, e.g. `/usr/local/lib/sbx`.

Runtime state is in `$XDG_RUNTIME_DIR/sbx/<sandbox>/`: the private bus, the
helpers' logs and sockets, and a directory per run, named after sbx's PID,
which `sbx enter` reads to join the sandbox with the same environment and
syscall filter.  It is removed when the run's last process exits.

Without `XDG_RUNTIME_DIR`, e.g. in a system service, sbx keeps its state in
`/run/sbx/<uid>`, a private directory it creates in `/run/sbx`, which
`make install` sets up with a `tmpfiles.d` entry.  D-Bus and X11 are then
unavailable.
