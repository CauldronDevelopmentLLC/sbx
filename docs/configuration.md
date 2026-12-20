# Configuration

A sandbox's ``config.yml``, in ``~/.config/sbx/containers/<name>``, may
contain:

- ``imports`` - Templates to build on, see *Templates*.
- ``use``     - Rules to apply, in addition to those its imports use.
- ``command`` - Command and arguments.
- ``home``    - The image a new home is filled from, ``skel`` by default, see
  *Images*.
- ``rules``   - Named lists of actions, see *Actions*.  If the first item is a
  string, it is the rule's help shown by ``sbx list-rules``.
- ``containers`` - Sandboxes run together, see *Containers*.
- ``link`` - ``{<container>: <ports> | [<ports>...]}``, in a container, the
  ports of other containers' ``localhost`` reachable on its own, see
  *Containers*.
- ``wait-port`` - ``<port>`` or ``{port: <port>, timeout: <seconds>}``, wait
  until a TCP port on ``localhost`` accepts connections before starting, e.g.
  for a container to wait for another's server.  A linked port is checked in
  the linked container.  Fails after ``timeout``, 60 seconds by default.
- ``create-hook``, ``pre-hook``, ``post-hook``, ``delete-hook`` - See
  *Hooks*.

Example, the complete config for the game
[Mindustry](https://mindustrygame.github.io/) with the jar in the sandbox's
home:

```yaml
imports: [global]
use: [gui, gpu, audio, private-home]
command: [java, -jar, Mindustry.jar]
```

The ``global`` template defines many rules, see ``sbx list-rules``.

Rules whose names start with ``_`` are private to their config, so they do
not collide with or override rules of the same name in other configs.

``~/.config/sbx/local.yml``, if it exists, holds the machine's defaults.  Its
``use`` is applied to every sandbox, after the sandbox's own, and the
sandbox's rules override its rules.  Other keys are ignored.  E.g. for a proxy
which only login shells know about:

```yaml
use: [_proxy]
rules:
  _proxy:
    - proxy: http://172.16.1.1:3128/
```

## Templates

A template is a ``<name>.yml`` file, or a ``<name>`` directory with a
``config.yml`` and any scripts it uses, looked up by name in
``~/.config/sbx/templates``, then in ``$SBX_LIB/templates``, so yours replace
those installed with sbx.  An import containing ``/`` or ending in ``.yml``
is a path instead, relative to the importing config.  A config's keys
override those of its imports, except ``use``, which adds to them, and
``rules``, see above.

``sbx create <name> -t <template>`` creates a sandbox importing the template,
``default`` if neither ``-t`` nor ``-r`` is given, ``global`` if only ``-r``
is.  ``-r`` and a command are added to the new config.  ``sbx template <name>
<template>`` saves a sandbox's config directory as a template and its home as
an image of the same name, which new sandboxes made from it are filled from.

Those installed with sbx bind their program's image read-only into each
sandbox made from them, which installs it on the first run, see *Images*:

```yaml
use: [browser, private-home, _local]
command: [/opt/brave/brave]
imports: [global]
rules:
  _local:
    - bind: {image: brave-browser, dst: /opt/brave}
```

Firefox based browsers, e.g. Floorp, keep a default profile per install path.
After copying a home from another install, choose its profile once with e.g.
``sbx run floorp -- --ProfileManager``.

## Containers

``containers`` runs several sandboxes together, as one, e.g. a web app's
server and a browser.  Each container is a config of its own, with the
sandbox's ``use`` and rules, a home in ``$SANDBOX_BASE/<container>`` and
``SANDBOX`` set to ``<sandbox>/<container>``.  Every sandbox made from a
template gets its own set:

```yaml
imports: [global]
use: [private-home]
containers:
  server:
    use: [cli]
    command: [npm, run, dev]
  browser:
    imports: [brave]
    command: [/opt/brave/brave, http://localhost:8080]
    link: {server: 8080} # The server's localhost:8080 on the browser's
    wait-port: 8080 # Until the server is ready
```

```sh
sbx create shop1 -t myapp
sbx run shop1               # Starts both
sbx enter shop1/server
```

Each container has its own network, mounts, processes, D-Bus, X11, portals and
syscall filter.  Containers reach each other only through ``link``: sbx relays
connections to a linked port on the container's ``localhost``, IPv4 or IPv6,
to the same port on the linked container's.  Links are one way, the server
cannot reach the browser above, and other ports stay unreachable.  Both
containers need their own network, ``net: none`` will do, not ``net: host``.
See also [Network](security.md#network).

A sandbox's config may add to a container of its template, with a section of
the same name.  The containers start in order.  When one exits the others keep
running, and the run ends when all have exited, with the first non-zero exit
code in their order.  SIGTERM or SIGINT stops them all.  The sandbox's
``pre-hook`` and ``post-hook`` run once, around all containers, and each
container's around its command.  ``sbx update`` updates the images of all
containers.  ``--command``, ``--usage`` and arguments are not supported.

## Images

An image is a directory of files, with its versions side by side and
``current`` pointing to the newest, looked up by name in
``~/.local/share/sbx/images``, then in ``$SBX_LIB/images``.  ``current`` is
resolved when a sandbox starts, so paths stay the same and updating does not
disturb running sandboxes.  A sandbox locks the versions it binds, which
updates keep until it exits.  Images are bound, e.g. a program's install, or
copied, e.g. into a new home by ``private-home`` and ``tmp-home``.  ``skel``
is ``/etc/skel``.

An image's definition, ``<name>.yml`` or ``<name>/config.yml`` in
``~/.config/sbx/images``, then in ``$SBX_LIB/images``, installs and updates
it with its ``update-hook``.  The name is the image's, so each image has one
definition, shared by every template binding it.  A definition may contain
only:

- ``update-hook`` - A shell script, run with ``bash``.
- ``update-use``  - Rules to add to the hook's sandbox.
- ``imports``, ``rules`` - As in a sandbox's config, e.g. for ``update-use``.

Binding a missing image runs its ``update-hook``, one at a time, so the
program is installed on the first run.  ``sbx update <sandbox>`` updates the
images the sandbox binds and ``sbx image update <image>...`` the images
given.  ``sbx image list`` lists images, installed or defined, and ``sbx
image delete <image>...`` deletes installed images, unless a running sandbox
uses them, keeping their definitions.

The hook runs in a sandbox, as it handles downloads, with the ``update``
rule and those in ``update-use``.  It may write only its image,
``$SBX_IMAGES/<image>``, and reads ``$SBX_LIB`` and the directory of its
definition, ``$UPDATE_DIR``, whose scripts it can call by name.  It gets
``SBX_LIB``, ``SBX_IMAGES`` and ``SANDBOX``, ``image/<image>``.  A non-zero
exit code aborts the operation.

```yaml
# ~/.config/sbx/images/myapp/config.yml, next to its "install" script
update-hook: install
update-use: [_wheels] # pip install --target in the update-hook
rules:
  _wheels:
    - bind: {path: ~/src/myapp/dist, dst: /wheels}
```

Install scripts use the helpers in ``$SBX_LIB/app.sh``.  They must verify
downloads before unpacking them and never run anything downloaded.

## Variables

Strings may reference environment variables, ``$NAME`` or ``${NAME}``, and
``~``, the host's home in host paths, e.g. ``bind``'s ``path``, and the
sandbox's ``HOME`` in the sandbox's, e.g. ``dst``.  sbx sets ``SANDBOX``,
``SANDBOX_HOME``, ``SANDBOX_BASE``, the sandbox's home, which holds its
containers' homes, else ``SANDBOX_HOME``, ``SANDBOX_CONFIG``,
``SANDBOX_ROOT``, ``APP_NAME`` (``org.sbx.<sandbox>``), ``HOME_IMAGE``, from
``home``, ``SBX_LIB``, where sbx's templates and images are installed, e.g.
``/usr/local/lib/sbx``, and ``SBX_IMAGES``, ``~/.local/share/sbx/images``.
They are not passed to the sandbox unless set with ``env``.

## Hooks

Shell scripts, run with ``bash``:

- ``create-hook`` - After ``sbx create``.
- ``pre-hook``    - Before the command starts.
- ``post-hook``   - After the command exits, with ``$SANDBOX_EXIT_CODE``.
- ``delete-hook`` - Before ``sbx delete`` removes any files.

They run on the host, with the variables above, e.g. to set up a ``git
worktree``.  The directory of the config defining the hook is prepended to
``PATH``, so scripts shipped with it can be called by name.  A non-zero exit
code aborts the operation.  Images have their own ``update-hook``, see
*Images*.

```yaml
pre-hook: setup.sh
post-hook: cleanup.sh "$SANDBOX_EXIT_CODE"
```

## Resource limits

With ``limits``, or ``--usage``, each run gets its own cgroup v2,
``<parent>/<sandbox>.<pid>``, where ``<pid>`` is sbx's.  bwrap is moved into
it before it starts.  pasta, sbx-portal and sbx-x11 stay outside.  If any
requested limit can't be applied, sbx names the problem and runs nothing.

The parent is ``--cgroup-parent`` or ``$SBX_CGROUP_PARENT``, a path under
``/sys/fs/cgroup``.  It must be writable, hold no processes and enable the
controllers needed in its ``cgroup.subtree_control``.  sbx must be in a cgroup
it may move processes from, e.g. a leaf of the same delegated subtree.  This
suits services, e.g. a unit with ``Delegate=yes`` which moves itself into a
leaf and creates a parent beside it.  Every sbx using a parent must run in the
same PID namespace, as sbx checks PIDs to find cgroups left by an sbx which was
killed, empty ones it removes when it starts.

Without a parent, systemd moves sbx into a new scope of the user, with
``Delegate=yes``.  systemd delegates ``cpu``, ``memory`` and ``pids`` to users
by default, ``cpuset`` needs a ``Delegate=`` override of ``user@.service``.

sbx stops a run at its ``time`` or ``cpu-time`` limit, and when it receives
SIGTERM or SIGINT, by sending SIGTERM to the run's processes and killing those
left after ``grace``.  The exit code is the command's, or 124 when stopped at
a time limit, like ``timeout``.  A run always dies with sbx, as with
``die-with-parent``.  ``sbx enter`` joins the run's cgroup, so it must be run
from a cgroup it may move processes from, too.

``--usage <path>`` writes a report when the run ends, to a new file renamed
over ``<path>``.  ``<path>`` should be where the sandbox can't write.

```json
{"exit": 0,               "stopped": null,
 "wall_ms": 31240,        "cpu_usec": 1632410000,
 "user_usec": 1598220000, "system_usec": 34190000,
 "memory_peak": 6012534784,
 "oom_kills": 0,          "memory_ooms": 0,
 "pids_peak": 41,         "pids_max_hits": 0,
 "limits": {"cpuset": "8-15", "memory": 6442450944}}
```

- ``exit``          - The command's exit code, negative for a signal.
- ``stopped``       - Why sbx stopped the run: ``time``, ``cpu-time``,
  ``signal`` or ``oom``, when the command was killed by SIGKILL and the cgroup
  had an OOM kill.  ``null`` otherwise.
- ``memory_peak``   - ``memory.peak``, Linux 5.19+.
- ``oom_kills``     - ``memory.events oom_kill``.
- ``memory_ooms``   - ``memory.events oom``, allocations which were about to
  fail, whether a process was OOM killed or got ``ENOMEM``.
- ``pids_peak``     - ``pids.peak``, ``null`` if the kernel lacks it.
- ``pids_max_hits`` - ``pids.events max``.

Requires Linux 5.14+, for ``cgroup.kill``.

## Grants

A grant adds access to a sandbox, or a container, which runs with
``request``.  Its ``sbx-broker`` applies and revokes grants to match the
grants file, from the start and within 2 seconds of a change or an expiry,
e.g. ``sbx grant revoke``.  ``allow-net``, ``host-port`` and ``listen-port``
need ``net: isolated``, the default.  Unmounting leaves files the sandbox
opened, or copied, with it.  A revoked ``allow-net`` stops open connections,
which time out, and a revoked port closes them.
Grants are in ``~/.local/share/sbx/grants/<sandbox>.yml``, or
``<sandbox>/<container>.yml``, where no sandbox can reach them.  Each is one
action with when it was granted, when it expires, if ever, and why:

```yaml
grants:
  - bind: {path: ~/datasets/imagenet}
    granted: 2026-12-20 16:02:11
    expires: 2026-12-21 16:02:11
    reason: Training data
  - listen-port: 3000
```

Only what the sandbox's ``request`` actions allow is granted, so narrowing
them takes grants away.  Others are skipped with a warning, as are paths which
are never granted, whatever ``request`` says: sbx's config and data,
``$XDG_RUNTIME_DIR``, ``/proc``, ``/sys``, ``~/.ssh``, ``~/.gnupg``, shell
startup files, ``~/.config/autostart``, ``~/.config/systemd``, container
engine sockets, ``/dev/uinput``, ``/dev/mem``, ``/dev/tty*`` and the like, and
any path containing one of them, e.g. ``~``.  Paths are resolved, symlinks
included, before they are checked and bound.  Expired grants are skipped.

```sh
sbx grant list [<sandbox>]          # Grants, numbered
sbx grant revoke <sandbox> <n>...   # <sandbox>/<container> for a container's
sbx grant edit <sandbox>
```

``sbx rename`` and ``sbx delete`` move or delete a sandbox's grants.  A bind
is mounted at its resolved path, in a mount point sbx creates if needed, which
fails under a read-only path.

A sandbox with ``request`` can ask for grants itself, the user approving each
in a dialog, see [Requests](security.md#requests).  It speaks HTTP on the
socket in ``$SBX_REQUEST``, e.g. with ``curl``, which answers ``GET /`` with
how to ask:

```sh
curl --unix-socket "$SBX_REQUEST" http://sbx/        # How to ask
curl --unix-socket "$SBX_REQUEST" http://sbx/limits  # What it may ask for
curl --unix-socket "$SBX_REQUEST" http://sbx/ \
  -d '{"bind": {"path": "~/data", "read-write": true}, "reason": "<why>"}'
```

A request is one action, as in the grants file.  It is answered, once the user
has, with status 200 if granted, 403 if refused, and JSON.
``$SBX_HELP`` says so, for agents which do not know sbx: ``To ask the user
for more access: curl --unix-socket <socket> http://sbx/``.

# Actions

### ``allow-net: <net> | [<net>...]``
Unblock ``<cidr>`` or one TCP port, ``<addr>:<port>`` or ``[<addr>]:<port>``
for IPv6, see [Network](security.md#network).

### ``allow-syscalls: <group> | [<group>...]``
Unblock syscall groups, see [Syscall filter](security.md#syscall-filter).

### ``args: [<arg>...]``
Pass arguments to ``bwrap``, e.g. ``args: [--unshare-pid]``.

### ``bind: <path> | {...}``
Bind a host path, read-only by default.  Keys:

- ``path``       - Source path.
- ``image``      - Bind an image instead, see [Images](#images), installing
  it first if it is missing.
- ``dst``        - Destination path, defaults to ``path``.
- ``read-write`` - Writable bind.
- ``dev``        - Allow device access.
- ``try``        - Skip if ``path`` does not exist.
- ``cwd``        - Use the current directory as ``path``.
- ``create``     - Create ``path`` if missing.  An image's name also fills it
  from the image, see [Images](#images).
- ``perms``      - Permissions of the destination, e.g. ``0o700``.

### ``chdir: <path>``
Set the working directory.

### ``dbus-forward: <name> | {name: <name>, methods: [<method>...]} | [...]``
Forward D-Bus names to the host's session bus, with ``methods`` only calls
of those methods and no signals, see
[D-Bus and portals](security.md#d-bus-and-portals).

### ``dev: <path> | {path: <path>, perms: <perms>}``
Mount a new ``/dev``.

### ``die-with-parent: <bool>``
Kill the sandbox when sbx exits.  Set by ``common``.  ``false`` lets it
outlive sbx, e.g. when the command starts an application and returns, unless
it has ``limits``.

### ``dir: <path> | {path: <path>, perms: <perms>}``
Create a directory.

### ``env: [<name>...] | {<name>: <value>...}``
Copy variables from sbx's environment, if set, or set them.

```yaml
- env: {PATH: /usr/bin:/bin}
- env: [LANG, TERM]
```

### ``file: <path> | {path: <path>, data: <data>, perms: <perms>}``
Create a file containing ``data``, empty by default.

### ``hide: <path> | [<path>...]``
Hide host paths.  Directories are covered with a ``tmpfs``, files with
``/dev/null``.  Missing paths are skipped.

### ``host-port: <ports> | [<ports>...]``
Forward TCP ports, e.g. ``631`` or ``8000-8010``, on the sandbox's
``localhost`` to the host's.

### ``ifdef: [<var>, <action>...]``
Apply the actions if the variable is set in sbx's environment, e.g.
``ifdef: [DISPLAY, {x11: untrusted}]``.

### ``ifeq: [<value1>, <value2>, <action>...]``, ``ifneq: ...``
Apply the actions if the values, after variable replacement, are equal or
not equal.

### ``limits: {<limit>: <value>...}``
Limit the run's resources, see [Resource limits](#resource-limits).  A limit
left out is not set, ``max`` clears one set by an earlier rule.

- ``cpuset``      - CPUs the run may use, e.g. ``8-15``.
- ``cpu``         - Bandwidth in CPUs, e.g. ``2.5``.
- ``memory``      - Bytes, with an optional ``K``, ``M``, ``G`` or ``T``
  suffix.  Files the run writes to a ``tmpfs`` count.
- ``memory-high`` - Bytes at which the run is throttled, at most ``memory``.
- ``swap``        - Bytes of swap, ``0`` disables it.
- ``pids``        - Processes and threads.
- ``cpu-time``    - Seconds of CPU time, summed over CPUs, before sbx stops
  the run.  Checked once a second.
- ``time``        - Seconds before sbx stops the run.
- ``grace``       - Seconds between SIGTERM and killing the run, ``5`` by
  default.

```yaml
- limits: {cpuset: $JOB_CPUS, memory: $JOB_MEMORY, swap: 0, pids: 256}
```

### ``listen-port: <ports> | [<ports>...]``
Forward TCP ports, e.g. ``8080`` or ``8000-8010``, on the host's
``127.0.0.1`` to the sandbox, e.g. for another sandbox to reach with
``host-port``.  With isolated networking only, see
[Network](security.md#network).

### ``net: host | isolated | none``
Network access, ``isolated`` by default, see [Network](security.md#network).
If several are requested, the most permissive wins.

### ``portal: <portal> | [<portal>...]``
Enable portals, see [D-Bus and portals](security.md#d-bus-and-portals).
``-<portal>`` disables one, whichever rule enables it, e.g. ``portal:
[-file-chooser]``.

### ``proc: <path> | {path: <path>, perms: <perms>}``
Mount a new ``/proc``.

### ``request: all | {<action>: <limits>...}``
What may be granted, see *Grants*.  Rules add to the limits.  ``all`` allows
asking for anything but what is never granted: any path, read-only or
read-write, device, network or port.

- ``bind: [<path>...]`` - Read-only binds of these paths or paths under them.
- ``bind-rw: [<path>...]`` - Read-write binds, or read-only, likewise.
- ``dev: [<glob>...]`` - Character devices matching, e.g. ``/dev/video*``.
- ``allow-net: [<net>...]`` - ``allow-net`` within these networks, with the
  port, if one is given.
- ``host-port: [<ports>...]``, ``listen-port: [<ports>...]`` - Ports within
  these.

```yaml
- request:
    bind: [~/datasets]
    dev: [/dev/video*]
    listen-port: [3000-3999]
```

Granted, a path is bound at the same path, ``{path: <path>, read-write: true}``
for read-write, ``{path: <device>, dev: true}`` for a device.

### ``proxy: <url> | true``
Set ``http_proxy``, ``https_proxy``, ``ftp_proxy`` and their upper case forms
to ``<url>`` or, with ``true``, copy those, ``all_proxy`` and ``no_proxy`` from
sbx's environment.  Connections to the proxies are allowed, see
[Network](security.md#network).

### ``ssh-agent: <key> | [<key>...]``
Offer these keys of the host's ssh-agent to the sandbox, at
``$XDG_RUNTIME_DIR/ssh-agent``, through ``sbx-broker``, see [SSH
agent](security.md#ssh-agent).  A key is a host path to its public key, e.g.
``~/.ssh/github.pub``, or its fingerprint, e.g. ``SHA256:…`` from ``ssh-add
-l``.  Rules add to the keys.  Skipped with a warning without
``SSH_AUTH_SOCK``.  Without a display, signing is refused, with a warning.

### ``symlink: [<target>, <path>]``
Create a symlink, e.g. ``symlink: [usr/bin, /bin]``.

### ``tmp-overlay: {path: <path>, image: <image>}``
Mount a writable directory, filled from the image, whose changes are
discarded on exit.

### ``tmpfs: <path> | {path: <path>, size: <bytes>, perms: <perms>}``
Mount a ``tmpfs``.

### ``use: <rule> | [<rule>...]``
Apply rules.

### ``x11: filtered | untrusted | trusted``
Allow access to ``$DISPLAY``, see [X11](security.md#x11).  If several are
requested, the most permissive wins.

### ``x11-allow: <setting> | [<setting>...]``
Let a sandbox with filtered X11 change server wide settings, which persist
after it exits: ``keyboard-control``, e.g. key repeat, the bell and LEDs,
``pointer-control``, e.g. acceleration, or ``screen-saver``.
