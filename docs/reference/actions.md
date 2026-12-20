# Actions

Every action a rule can contain, alphabetically.  A rule, under `rules` in a
config, is a list of actions, each a mapping of the action's name to its
parameters.  Strings in a rule are not actions: the first, if any, is the
rule's help, shown by [`sbx list-rules`](#cli-list-rules).  An unknown action
is an error.

```yaml
rules:
  _project:
    - Read-write access to my project.
    - bind: {path: ~/src/project, read-write: true}
    - env: {PROJECT: ~/src/project}
```

Strings may reference variables, see [Variables](variables.md).  In host
paths, e.g. `bind`'s `path`, `~` is the host's home.  In sandbox paths, e.g.
`dst`, it is the sandbox's `HOME`, as set by `env` so far, else the host's.
`perms` is octal, e.g. `0o700`, or `0700` unquoted, which YAML reads as octal.

(action-allow-net)=
## `allow-net`

    allow-net: <net> | [<net>...]

Unblock networks the isolated network blocks: private, shared, link-local and
multicast ranges.  `<net>` is a CIDR, e.g. `10.8.0.0/16`, or one TCP port,
`<addr>:<port>`, or `[<addr>]:<port>` for IPv6.  The host's own addresses
stay blocked.  Only with `net: isolated`.  See
[Network access](../guides/network.md).

```yaml
- allow-net: [10.8.0.0/16, 192.168.1.10:5432, '[fd00::5]:443']
```

(action-allow-syscalls)=
## `allow-syscalls`

    allow-syscalls: <group> | [<group>...]

Unblock groups of syscalls the sandbox's seccomp filter blocks:

| Group      | Blocks                                                      |
|------------|-------------------------------------------------------------|
| `sockets`  | Socket families other than `AF_UNIX`, `AF_INET`, `AF_INET6` and `AF_NETLINK`, e.g. `AF_ALG` |
| `io-uring` | `io_uring_setup`, `io_uring_enter`, `io_uring_register`     |
| `keyring`  | `keyctl`, `add_key`, `request_key`                          |
| `userns`   | Creating user namespaces                                    |

Terminal input injection, `TIOCSTI` and `TIOCLINUX`, is always blocked.  The
`userns` rule allows `userns`, for programs with their own sandbox, e.g.
Chromium and Electron.  See [Security model](../concepts/security.md).

```yaml
- allow-syscalls: userns
```

(action-args)=
## `args`

    args: [<arg>...]

Pass arguments to `bwrap`, each with variables expanded.

```yaml
- args: [--clearenv, --unshare-pid]
```

(action-bind)=
## `bind`

    bind: <path> | {<key>: <value>...}

Bind a host path into the sandbox, read-only by default.  A string is
`{path: <path>}`.

| Key          | Value                                                     |
|--------------|-----------------------------------------------------------|
| `path`       | Host path to bind.                                        |
| `cwd`        | `true`: bind the current directory instead of `path`.     |
| `image`      | Bind this image's current version instead of `path`, installing it with its `update-hook` if missing, see [Images](../guides/images.md).  The version is locked for the run, so updates keep it. |
| `dst`        | Path in the sandbox, `path` by default.                   |
| `read-write` | `true`: writable.                                         |
| `dev`        | `true`: allow device access, writable.                    |
| `try`        | `true`: skip if `path` does not exist.                    |
| `create`     | `true`: create `path` on the host if missing.  An image's name also fills it from the image when created. |
| `perms`      | Permissions of the destination, e.g. `0o700`.             |

```yaml
- bind: /usr/share
- bind: {cwd: true, read-write: true}
- bind: {path: /dev/dri, dev: true}
- bind: {image: claude-code, dst: /opt/claude-code}
- bind: {path: $SANDBOX_HOME, dst: $HOME, create: $HOME_IMAGE,
         read-write: true}
```

(action-chdir)=
## `chdir`

    chdir: <path>

Set the command's working directory, a path in the sandbox.

```yaml
- chdir: ~/project
```

(action-dbus-forward)=
## `dbus-forward`

    dbus-forward: <name> | {name: <name>, methods: [<method>...]} | [...]

Forward D-Bus names on the sandbox's private bus to the host's session bus.
With `methods`, only calls of those methods are forwarded, and no signals.
Rules add to the methods, a name without `methods` forwards everything.
Gives the sandbox a private bus served by `sbx-portal`, as `portal` does, and
needs a desktop session, `XDG_RUNTIME_DIR`.

```yaml
- dbus-forward:
    name: org.freedesktop.ScreenSaver
    methods: [Inhibit, UnInhibit]
```

(action-dev)=
## `dev`

    dev: <path> | {path: <path>, perms: <perms>}

Mount a new `/dev` at `path`.

```yaml
- dev: /dev
```

(action-die-with-parent)=
## `die-with-parent`

    die-with-parent: <bool>

Kill the sandbox when sbx exits.  Off by default, set by `common`.  `false`
lets the sandbox outlive sbx, e.g. when the command starts an application and
returns, unless it has [`limits`](#action-limits) or
[`--usage`](#cli-run), with which a run always dies with sbx.

```yaml
- die-with-parent: false
```

(action-dir)=
## `dir`

    dir: <path> | {path: <path>, perms: <perms>}

Create a directory in the sandbox.  `perms` applies only if it is new.

```yaml
- dir: {path: ~/.cache, perms: 0o700}
```

(action-env)=
## `env`

    env: <name> | [<name>...] | {<name>: <value>...}

Copy variables from sbx's environment into the sandbox, those set, or set
them, with variables in the values expanded.  `common` clears the environment
first, with `args: [--clearenv]`.

```yaml
- env: [LANG, TERM]
- env: {PATH: /usr/bin:/bin, PROJECT: $SANDBOX}
```

(action-file)=
## `file`

    file: <path> | {path: <path>, data: <data>, perms: <perms>}

Create a file in the sandbox containing `data`, empty by default.  `data` is
not expanded.

```yaml
- file:
    path: ~/.config/app/settings.ini
    data: |
      [General]
      telemetry=false
```

(action-hide)=
## `hide`

    hide: <path> | [<path>...]

Hide paths in the sandbox, e.g. under an earlier bind, given by their host
path.  Directories are covered with an empty `tmpfs`, files with `/dev/null`.
Paths missing on the host are skipped.

```yaml
- hide: [~/.config/app/tokens, /etc/shadow]
```

(action-host-port)=
## `host-port`

    host-port: <ports> | [<ports>...]

Forward TCP ports on the sandbox's `localhost` to the host's, so the sandbox
reaches services listening there.  `<ports>` is a port, e.g. `631`, or a
range, e.g. `8000-8010`.  Only with `net: isolated`.

```yaml
- host-port: [631, 8000-8010]
```

(action-ifdef)=
## `ifdef`

    ifdef: [<var>, <action>...]

Apply the actions if the variable is set in sbx's environment, which includes
those sbx sets, see [Variables](variables.md).

```yaml
- ifdef: [DISPLAY, {x11: filtered}]
- ifdef:
  - WAYLAND_DISPLAY
  - env: WAYLAND_DISPLAY
  - bind: $XDG_RUNTIME_DIR/$WAYLAND_DISPLAY
```

(action-ifeq)=
## `ifeq`

    ifeq: [<value1>, <value2>, <action>...]

Apply the actions if the values are equal, after variable expansion.

```yaml
- ifeq: [$XDG_SESSION_TYPE, wayland, {env: {MOZ_ENABLE_WAYLAND: 1}}]
```

(action-ifneq)=
## `ifneq`

    ifneq: [<value1>, <value2>, <action>...]

Apply the actions if the values are not equal, after variable expansion.

```yaml
- ifneq: [$SANDBOX, scratch, {use: private-home}]
```

(action-limits)=
## `limits`

    limits: {<limit>: <value>...}

Limit the run's resources.  Each run gets its own cgroup v2, with the limits
given.  A limit left out is not set, `max` clears one set by an earlier rule.
Values may reference variables.  See [Resource limits](../guides/limits.md).

| Limit         | Value                                                     |
|---------------|-----------------------------------------------------------|
| `cpuset`      | CPUs the run may use, e.g. `8-15` or `0,2,4-7`.           |
| `cpu`         | Bandwidth in CPUs, e.g. `2.5`.                            |
| `memory`      | Bytes, with an optional `K`, `M`, `G` or `T` suffix, e.g. `6G`.  Files the run writes to a `tmpfs` count. |
| `memory-high` | Bytes at which the run is throttled, at most `memory`.    |
| `swap`        | Bytes of swap, `0` disables it.                           |
| `pids`        | Processes and threads.                                    |
| `cpu-time`    | Seconds of CPU time, summed over CPUs, before sbx stops the run.  Checked once a second. |
| `time`        | Seconds before sbx stops the run.                         |
| `grace`       | Seconds between SIGTERM and killing the run, `5` by default. |

```yaml
- limits: {cpuset: $JOB_CPUS, memory: $JOB_MEMORY, swap: 0, pids: 256}
- limits: {time: 3600, grace: 10}
```

The kernel enforces `cpuset`, `cpu`, `memory`, `memory-high`, `swap` and
`pids`, in the cgroup's `cpuset.cpus`, `cpu.max`, `memory.max`,
`memory.high`, `memory.swap.max` and `pids.max`.  If any limit can't be
applied, sbx says why and runs nothing.  Requires Linux 5.14 or later, for
`cgroup.kill`.

**The cgroup.**  With `limits`, or [`sbx run --usage`](#cli-run), the run's
cgroup is `<parent>/<sandbox>.<pid>`, where `<pid>` is sbx's and a
container's `/` becomes `.`.  bwrap is moved into it before it starts.
`pasta`, `sbx-portal`, `sbx-x11` and `sbx-broker` stay outside.

The parent is [`--cgroup-parent`](#cli-run) or
[`$SBX_CGROUP_PARENT`](#var-sbx-cgroup-parent), a path under
`/sys/fs/cgroup`.  It must be writable, hold no processes and enable the
controllers needed in its `cgroup.subtree_control`.  sbx must be in a cgroup
it may move processes from, e.g. a leaf of the same delegated subtree.  This
suits services, e.g. a unit with `Delegate=yes` which moves itself into a
leaf and creates a parent beside it.  Every sbx using a parent must run in
the same PID namespace: when it starts, sbx removes empty cgroups in the
parent left by an sbx which was killed, found by their PID.

Without a parent, systemd moves sbx into a new scope of the user, with
`Delegate=yes`, which becomes the parent.  systemd delegates `cpu`, `memory`
and `pids` to users by default, `cpuset` needs a `Delegate=` override of
`user@.service`.

**Stopping.**  sbx stops a run at its `time` or `cpu-time` limit, when it
receives SIGTERM or SIGINT, and when the command exits: it sends SIGTERM to
the run's processes and kills those left after `grace`.  The exit code is the
command's, or 124 when stopped at a time limit, like `timeout`.  A run always
dies with sbx, even if sbx is killed, as with `die-with-parent`.
[`sbx enter`](#cli-enter) joins the run's cgroup, so it must run in a cgroup
it may move processes from, too.

**Usage report.**  `sbx run --usage <path>` writes a report when the run
ends, to a new file renamed over `<path>`.  `<path>` should be where the
sandbox can't write.  The memory and pids controllers are needed for it.

```json
{"exit": 0,               "stopped": null,
 "wall_ms": 31240,        "cpu_usec": 1632410000,
 "user_usec": 1598220000, "system_usec": 34190000,
 "memory_peak": 6012534784,
 "oom_kills": 0,          "memory_ooms": 0,
 "pids_peak": 41,         "pids_max_hits": 0,
 "limits": {"cpuset": "8-15", "memory": 6442450944}}
```

| Field           | Value                                                   |
|-----------------|---------------------------------------------------------|
| `exit`          | The command's exit code, as bwrap returns it, negative if bwrap was killed by a signal. |
| `stopped`       | Why sbx stopped the run: `time`, `cpu-time`, `signal`, or `oom` when the command was killed by SIGKILL and the cgroup had an OOM kill.  `null` otherwise. |
| `wall_ms`       | Wall clock time, in milliseconds.                       |
| `cpu_usec`, `user_usec`, `system_usec` | CPU time, from `cpu.stat`.       |
| `memory_peak`   | `memory.peak`, Linux 5.19 or later, else `null`.        |
| `oom_kills`     | `memory.events` `oom_kill`.                             |
| `memory_ooms`   | `memory.events` `oom`: allocations which were about to fail, whether a process was OOM killed or got `ENOMEM`. |
| `pids_peak`     | `pids.peak`, `null` if the kernel lacks it.             |
| `pids_max_hits` | `pids.events` `max`.                                    |
| `limits`        | The limits applied, sizes in bytes.                     |

(action-listen-port)=
## `listen-port`

    listen-port: <ports> | [<ports>...]

Forward TCP ports on the host's `127.0.0.1` to the sandbox's loopback, e.g.
for another sandbox to reach with `host-port`.  `<ports>` is a port, e.g.
`8080`, or a range, e.g. `8000-8010`.  Servers bound to `127.0.0.1` in the
sandbox receive the connections.  Only with `net: isolated`.

```yaml
- listen-port: 8080
```

(action-net)=
## `net`

    net: host | isolated | none

The sandbox's network.  If several rules set it, the most permissive wins.

| Mode       | Network                                                     |
|------------|-------------------------------------------------------------|
| `host`     | The host's, including local networks, services on the host and its abstract Unix sockets. |
| `isolated` | The default.  Its own, with internet access through `pasta`.  Private, shared, link-local and multicast ranges and the host's addresses are blocked.  DNS goes to the host's resolver. |
| `none`     | Its own, loopback only.                                     |

The rules `host-net` and `no-net` set `host` and `none`.  See
[Network access](../guides/network.md).

```yaml
- net: none
```

(action-portal)=
## `portal`

    portal: <portal> | [<portal>...]

Enable XDG desktop portals on the sandbox's private D-Bus, served by
`sbx-portal`.  `-<portal>` disables one, whichever rule enables it.  Needs a
desktop session, `XDG_RUNTIME_DIR`.

| Portal            | What it does                                          |
|-------------------|-------------------------------------------------------|
| `file-chooser`    | Files chosen in the host's dialog, and only those, are exposed through the host's document portal. |
| `open-uri`        | `http`, `https`, `mailto` and `magnet` links open in the host's default application, files only after the user picks one.  Executables are refused. |
| `print`           | Printing through the host's print dialog.             |
| `settings`        | Forwarded to the host's portal.                       |
| `network-monitor` | Forwarded to the host's portal.                       |
| `proxy-resolver`  | Forwarded to the host's portal.                       |

The `dbus` rule enables all of them.  See
[Security model](../concepts/security.md).

```yaml
- portal: [-file-chooser]
```

(action-proc)=
## `proc`

    proc: <path> | {path: <path>, perms: <perms>}

Mount a new `/proc`, of the sandbox's processes, at `path`.

```yaml
- proc: /proc
```

(action-proxy)=
## `proxy`

    proxy: <url> | true

With a URL, set `http_proxy`, `https_proxy`, `ftp_proxy` and their upper case
forms to it.  With `true`, copy those, `all_proxy` and `no_proxy`, and their
upper case forms, from sbx's environment, those set.  Connections to the
proxies are allowed, only on their port, which the URL must give.  A proxy on
the host's loopback is forwarded as with `host-port`, others are allowed as
with `allow-net`.  Hostnames are resolved when the sandbox starts.  The
`proxy` rule is `proxy: true`.

```yaml
- proxy: http://172.16.1.1:3128/
```

(action-request)=
## `request`

    request: all | {<kind>: <limit> | [<limit>...]...}

What the sandbox may ask the user to grant, see
[Grants file and request API](grants.md).  Rules add to the limits.  Narrowing
them takes away grants made before.  What is [never
granted](#never-granted) is refused, whatever the limits.

| Kind          | Limits                                                  |
|---------------|---------------------------------------------------------|
| `bind`        | Paths.  Read-only binds of these or paths under them.   |
| `bind-rw`     | Paths.  Read-write or read-only binds of these or paths under them. |
| `dev`         | Globs.  Character devices matching, e.g. `/dev/video*`. |
| `allow-net`   | Networks, as `allow-net`.  `allow-net` within one of them, and, if it has a port, only to that port. |
| `host-port`   | Ports or ranges.  `host-port` within one of them.       |
| `listen-port` | Ports or ranges.  `listen-port` within one of them.     |

`all` allows asking for anything but what is never granted: any path,
read-only or read-write, device, network or port.  That is `bind: /`,
`bind-rw: /`, `dev: /dev/*`, `allow-net: [0.0.0.0/0, ::/0]`, `host-port:
1-65535` and `listen-port: 1-65535`.

```yaml
- request:
    bind: [~/datasets]
    dev: /dev/video*
    listen-port: 3000-3999
```

Starts `sbx-broker`, which sets [`SBX_REQUEST`](#var-sbx-request) and
[`SBX_HELP`](#var-sbx-help) in the sandbox.  Network grants need `net:
isolated`.  Without a display, or with `x11: trusted`, requests are refused,
with a warning.

(action-ssh-agent)=
## `ssh-agent`

    ssh-agent: <key> | [<key>...]

Offer these keys of the host's ssh-agent to the sandbox, through
`sbx-broker`, which asks the user to approve each signature.  A key is a host
path to its public key, e.g. `~/.ssh/github.pub`, or its fingerprint, e.g.
`SHA256:…` from `ssh-add -l`.  Rules add to the keys.  The sandbox's
`SSH_AUTH_SOCK` is `$XDG_RUNTIME_DIR/ssh-agent`.  Skipped with a warning
without `SSH_AUTH_SOCK`.  Without a display, or with `x11: trusted`, signing
is refused, with a warning.  See [SSH keys](../guides/ssh-agent.md).

```yaml
- ssh-agent: [~/.ssh/github.pub]
```

(action-symlink)=
## `symlink`

    symlink: [<target>, <path>]

Create a symlink at `path` in the sandbox, pointing to `target`.

```yaml
- symlink: [usr/bin, /bin]
```

(action-tmp-overlay)=
## `tmp-overlay`

    tmp-overlay: {path: <path>, image: <image>}

Mount a writable overlay at `path` in the sandbox, filled from a copy of the
image.  Changes are discarded on exit.  The `tmp-home` rule uses it for a
temporary home.

```yaml
- tmp-overlay: {path: $HOME, image: $HOME_IMAGE}
```

(action-tmpfs)=
## `tmpfs`

    tmpfs: <path> | {path: <path>, size: <bytes>, perms: <perms>}

Mount an empty `tmpfs` at `path` in the sandbox, of at most `size` bytes if
given.

```yaml
- tmpfs: {path: /tmp, size: 1073741824}
```

(action-use)=
## `use`

    use: <rule> | [<rule>...]

Apply rules.  Each rule is applied once per run, whichever rules use it.  A
rule whose name starts with `_` is the one in the config of the rule or
config using it.  Names may reference variables, e.g. `x11-$X11_MODE`.

```yaml
- use: [common, x11]
```

(action-x11)=
## `x11`

    x11: filtered | untrusted | trusted

Allow access to the X display, `$DISPLAY`.  If several rules set it, the most
permissive wins.  Needs `DISPLAY` and a desktop session, `XDG_RUNTIME_DIR`.

| Level       | Access                                                     |
|-------------|------------------------------------------------------------|
| `filtered`  | Through `sbx-x11`, a proxy which drops requests reading or injecting other clients' input or reading their windows. |
| `untrusted` | The X server's SECURITY extension restricts the sandbox, with a cookie of its own per run. |
| `trusted`   | Full access, with a cookie of its own per run.             |

The rules `x11`, `x11-untrusted` and `x11-trusted` set these if `DISPLAY` is
set.  See [Security model](../concepts/security.md).

```yaml
- ifdef: [DISPLAY, {x11: filtered}]
```

(action-x11-allow)=
## `x11-allow`

    x11-allow: <setting> | [<setting>...]

Let a sandbox with filtered X11 change server wide settings, which persist
after it exits.

| Setting            | Allows                                          |
|--------------------|-------------------------------------------------|
| `keyboard-control` | Keyboard settings, e.g. key repeat, the bell and LEDs. |
| `pointer-control`  | Pointer settings, e.g. acceleration.            |
| `screen-saver`     | The screen saver's settings.                    |

```yaml
- x11-allow: keyboard-control
```
