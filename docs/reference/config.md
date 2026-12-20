# Config files

Where sbx keeps its files, how configs are loaded, and every key a config may
contain.  Configs are YAML.  For the ideas behind them, see
[Configuration model](../concepts/configuration.md).

## Files

`~/.config` is `$XDG_CONFIG_HOME` and `~/.local/share` is `$XDG_DATA_HOME`, if
set.

| Path                                         | Holds                        |
|----------------------------------------------|------------------------------|
| `~/.config/sbx/containers/<sandbox>/config.yml` | A sandbox's config, with any scripts its hooks call. |
| `~/.config/sbx/local.yml`                    | The machine's defaults, see [local.yml](#local-yml). |
| `~/.config/sbx/templates/<name>.yml` or `<name>/config.yml` | Your templates. |
| `~/.config/sbx/images/<name>.yml` or `<name>/config.yml` | Your image definitions. |
| `~/.local/share/sbx/containers/<sandbox>`   | A sandbox's home, which holds its containers' homes. |
| `~/.local/share/sbx/images/<name>`           | Installed images, their versions side by side and `current` pointing to the newest. |
| `~/.local/share/sbx/grants/<sandbox>.yml` or `<sandbox>/<container>.yml` | Grants, see [Grants file and request API](grants.md). |
| `$SBX_LIB/templates`, `$SBX_LIB/images`      | Templates, image definitions and images installed with sbx, e.g. in `/usr/local/lib/sbx`. |
| `$XDG_RUNTIME_DIR/sbx/<sandbox>/`            | A running sandbox's state and logs: `portal.log`, `x11.log`, `broker.log`.  `/run/sbx/<uid>/sbx/<sandbox>/` without `XDG_RUNTIME_DIR`. |

Templates and images are looked up by name in your directory first, then in
`$SBX_LIB`, so yours replace those installed with sbx.

## Loading

A run loads `local.yml`, then the sandbox's config.  Each config's `imports`
are loaded before the rest of it, each config only once.

- Keys override those of configs loaded earlier, so a config's keys override
  its imports'.  `use` adds to them instead.
- `rules` override rules of the same name loaded earlier.  A rule whose name
  starts with `_` is private to its config, so it neither collides with nor
  overrides rules of the same name in other configs.
- Rules are applied in load order, each config's `use` in turn, then
  `local.yml`'s, then the sandbox's grants.  Each rule is applied once.

Unknown keys are ignored.

## Keys

(key-command)=
### `command`

    command: [<program>, <arg>...]

The command the sandbox runs, with variables expanded, in a login shell,
`bash -l`, so `~/.profile` is read.  Required, unless given with
[`sbx run -C`](#cli-run).  Arguments to `sbx run` are appended.

```yaml
command: [java, -jar, Mindustry.jar]
```

(key-containers)=
### `containers`

    containers: {<container>: <config>...}

Sandboxes run together, as one, see [Containers](../guides/containers.md).
Each container is a config of its own, with any key but `containers`, and
gets the sandbox's `use` and rules in addition to its own.  Its home is
`$SANDBOX_BASE/<container>` and `SANDBOX` is `<sandbox>/<container>`.  A
container name may not be empty, contain `/` or start with `.`.

A config may add to a container of its imports with a section of the same
name.  Containers are started in order, without waiting for each other, see
[`wait-port`](#key-wait-port).  When one exits the others keep running.  The
run ends when all have exited, with the first non-zero exit code in their
order.  SIGTERM or SIGINT stops them all.  The sandbox's `pre-hook` and
`post-hook` run once, around all containers, each container's around its
command.  Each container has its own network, mounts, processes, D-Bus, X11,
portals, syscall filter and grants.  `sbx run`'s `--command`, `--usage` and
arguments are not supported.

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
    link: {server: 8080}
    wait-port: 8080
```

(key-create-hook)=
### `create-hook`

    create-hook: <script>

A [hook](#hooks) run by [`sbx create`](#cli-create) after it writes the
config.  If it fails, `sbx create` exits with its exit code, leaving the
sandbox created.

(key-delete-hook)=
### `delete-hook`

    delete-hook: <script>

A [hook](#hooks) run by [`sbx delete`](#cli-delete) before it asks for
confirmation and removes any files.  If it fails, nothing is deleted.

(key-home)=
### `home`

    home: <image>

The image a new home is filled from, `skel` by default, which is
`/etc/skel`.  Sets [`HOME_IMAGE`](#var-home-image), which the `private-home`
and `tmp-home` rules use.  [`sbx template`](#cli-template) sets it to the
template's image.

```yaml
home: my-template
```

(key-imports)=
### `imports`

    imports: [<template>...]

Configs to build on, loaded first.  A name is a template's, looked up in
`~/.config/sbx/templates`, then in `$SBX_LIB/templates`, as `<name>.yml` or
`<name>/config.yml`.  A name containing `/` or ending in `.yml` is a path,
relative to the importing config.  The `global` template holds the rules
installed with sbx, see [`sbx list-rules`](#cli-list-rules).

```yaml
imports: [global, ./extra.yml]
```

(key-link)=
### `link`

    link: {<container>: <ports> | [<ports>...]...}

In a container, the ports of other containers' `localhost` reachable on its
own.  sbx relays connections to a linked port on the container's `localhost`,
IPv4 or IPv6, to the same port on the linked container's.  `<ports>` is a
port or a range, e.g. `8000-8010`.  Links are one way.  Both containers need
their own network: not `net: host`.

```yaml
link: {server: 8080, db: [5432]}
```

(key-post-hook)=
### `post-hook`

    post-hook: <script>

A [hook](#hooks) run by [`sbx run`](#cli-run) after the command exits, with
its exit code in `SANDBOX_EXIT_CODE`.  If it fails, `sbx run` exits with its
exit code instead of the command's.

```yaml
post-hook: cleanup.sh "$SANDBOX_EXIT_CODE"
```

(key-pre-hook)=
### `pre-hook`

    pre-hook: <script>

A [hook](#hooks) run by [`sbx run`](#cli-run) before the sandbox is set up.
If it fails, nothing runs and `sbx run` exits with its exit code.

```yaml
pre-hook: setup.sh
```

(key-rules)=
### `rules`

    rules: {<rule>: [<help>, <action>...]...}

Named lists of [actions](actions.md).  If the first item is a string, it is
the rule's help, shown by [`sbx list-rules`](#cli-list-rules).  Names
starting with `_` are private to the config.

```yaml
rules:
  _project:
    - My project, read-write.
    - bind: {path: ~/src/project, read-write: true}
```

(key-update-hook)=
### `update-hook`

    update-hook: <script>

Only in an image definition.  Installs or updates the image, see
[Image definitions](#image-definitions).

(key-update-use)=
### `update-use`

    update-use: [<rule>...]

Only in an image definition.  Rules to add to the `update-hook`'s sandbox,
see [Image definitions](#image-definitions).

(key-use)=
### `use`

    use: <rule> | [<rule>...]

Rules to apply, in addition to those its imports use.  Names may reference
variables, see [`use`](#action-use).

```yaml
use: [gui, gpu, audio, private-home]
```

(key-wait-port)=
### `wait-port`

    wait-port: <port> | {port: <port>, timeout: <seconds>}

Wait, after the `pre-hook`, until a TCP port on `localhost` in the sandbox's
network accepts connections before starting the command, e.g. for a container
to wait for another's server.  A linked port is checked in the linked
container.  Fails after `timeout`, 60 seconds by default.

```yaml
wait-port: {port: 8080, timeout: 120}
```

## Hooks

Hooks are shell scripts run with `bash -c` on the host, not in the sandbox,
with sbx's environment, including the [variables](variables.md) it sets.  The
directory of the config which defines the hook is prepended to `PATH`, so
scripts shipped with it can be called by name.  A non-zero exit code fails
the hook.

```yaml
pre-hook: git -C ~/src/project worktree add "$SANDBOX_HOME/project"
```

(local-yml)=
## local.yml

`~/.config/sbx/local.yml`, if it exists, holds the machine's defaults.  Its
`use` is applied to every sandbox, after the sandbox's own, and its `imports`
and `rules` are loaded, but the sandbox's rules override its rules.  Other keys
are ignored.  `sbx list-rules` shows its rules too.

```yaml
use: [_proxy]
rules:
  _proxy:
    - proxy: http://172.16.1.1:3128/
```

## Image definitions

`<name>.yml` or `<name>/config.yml` in `~/.config/sbx/images`, then in
`$SBX_LIB/images`, defines the image `<name>`.  It may contain only
`update-hook`, `update-use`, `imports` and `rules`.  `update-hook` and
`update-use` are an error in any other config.

The `update-hook` runs with `bash` in a sandbox named `image/<name>`, with
the `update` rule and those in `update-use`.  It may write only the image,
`$SBX_IMAGES/<name>`, and reads `$SBX_LIB` and the definition's directory,
`$UPDATE_DIR`, which is prepended to its `PATH`.  Its environment has
`SBX_LIB`, `SBX_IMAGES` and `SANDBOX`.  A non-zero exit code aborts the
install or update.  See [Images and updates](../guides/images.md).

```yaml
# ~/.config/sbx/images/myapp/config.yml, next to its "install" script
update-hook: install
update-use: [_wheels]
rules:
  _wheels:
    - bind: {path: ~/src/myapp/dist, dst: /wheels}
```
