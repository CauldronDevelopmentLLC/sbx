# Configuration model

How sbx's YAML configs are structured and combined: rules, templates,
`local.yml`, variables and hooks.  [Config files](../reference/config.md)
and [Actions](../reference/actions.md) list every key and action.

## Config files

Each sandbox has a config, `~/.config/sbx/containers/<name>/config.yml`.
`sbx create` writes one which imports a template, and `sbx edit` opens it in
`$EDITOR`.  The complete config of a sandbox for the game
[Mindustry](https://mindustrygame.github.io/), with the jar in its home:

```yaml
imports: [global]
use: [gui, gpu, audio, private-home]
command: [java, -jar, Mindustry.jar]
```

- [`imports`](#key-imports) - Templates to build on, see *Templates*.
- [`use`](#key-use) - Rules to apply.
- [`command`](#key-command) - The command and its arguments.
- [`rules`](#key-rules) - Rules defined here, see *Rules*.

Other keys set the home image, containers and hooks, see
[Config files](../reference/config.md).

## Rules

A rule is a named list of actions.  An action is a one key mapping, e.g.
`bind: /etc` or `env: {PATH: /usr/bin:/bin}`.  If a rule's first item is a
string, it is the rule's help, which `sbx list-rules` shows.  A rule may apply
other rules with the `use` action:

```yaml
rules:
  _project:
    - Access to the project and its data.
    - use: [cli]
    - bind: {path: ~/src/project, read-write: true}
    - bind: ~/datasets
```

The `global` template defines the rules every template builds on, e.g.
`common`, `gui`, `cli` and `private-home`.  `sbx list-rules` lists them, or
`sbx list-rules -c <template>` those a template sees.

Each rule is applied once, however often it is used.  Actions add up across
rules, e.g. binds and ports.  Where only one value can hold:

- `net` and `x11` - The most permissive requested wins.
- `limits` - A later rule overrides a limit, `max` clears it.
- `portal` - `-<portal>` disables a portal, whichever rule enables it.

`ifdef`, `ifeq` and `ifneq` apply actions only if a variable is set, or two
values are equal or not, e.g. the `x11` rule applies `x11: filtered` only if
`DISPLAY` is set.

### Private rules

Rules whose names start with `_` are private to the config defining them.
Only `use` in the same config finds them, so they never collide with or
override rules of the same name elsewhere.  Templates use `_local` for their
own actions.

## Imports and overrides

A config imports templates by name, or by path if the import contains `/` or
ends in `.yml`, relative to the importing config.  Imports are loaded first,
then the config itself, each file once.  So:

- `use` adds up.  The imports' rules are applied first, then the config's.
- A rule defined again replaces the earlier one of the same name.
- Other keys, e.g. `command` or a hook, replace the imports'.

## Templates

A template is a config shared by sandboxes, a `<name>.yml` file or a `<name>`
directory with a `config.yml` and any scripts its hooks use.  sbx looks
templates up by name in `~/.config/sbx/templates`, then in
`$SBX_LIB/templates`, so yours replace those installed with sbx.

`sbx create <name> -t <template>` writes a config which imports the template,
`default` if neither `-t` nor `-r` is given, `global` if only `-r` is.  The
rules given with `-r` and a command are added to the new config.
`sbx template <name> <template>` saves a sandbox's config directory as a
template, and its home as an image of the same name which new sandboxes made
from it are filled from.

The templates installed with sbx bind their program's image read-only into
each sandbox made from them, which installs it on the first run, see
[Images](../guides/images.md):

```yaml
use: [browser, private-home, _local]
command: [/opt/brave/brave]
imports: [global]
rules:
  _local:
    - The shared Brave install, read-only.
    - bind: {image: brave-browser, dst: /opt/brave}
```

Firefox based browsers, e.g. Floorp, keep a default profile per install path.
After copying a home from another install, choose its profile once with e.g.
`sbx run floorp -- --ProfileManager`.

## Local rules

`~/.config/sbx/local.yml`, if it exists, holds the machine's defaults.  Its
`use` is applied to every sandbox, after the sandbox's own, and a sandbox's
rules override its rules.  Other keys are ignored.  E.g. for a proxy which
only login shells know about:

```yaml
use: [_proxy]
rules:
  _proxy:
    - proxy: http://172.16.1.1:3128/
```

## Variables

Strings in actions may reference environment variables, `$NAME` or
`${NAME}`.  A variable which is not set is left as it is.  `~` is the host's
home in host paths, e.g. `bind`'s `path`, and the sandbox's `HOME` in the
sandbox's, e.g. `dst`.

Besides sbx's own environment, sbx sets variables for the rules and hooks,
e.g. [`SANDBOX`](#var-sandbox), the sandbox's name,
[`SANDBOX_HOME`](#var-sandbox-home), its home on the host, and
[`SBX_LIB`](#var-sbx-lib), where sbx's templates and images are installed.
[Variables](../reference/variables.md) lists them all.

The sandbox's environment is separate: `common` clears it and passes only a
few variables.  A variable reaches the sandbox only if a rule sets or copies
it with [`env`](#action-env).

## Hooks

Hooks are shell scripts, run with `bash` on the host, unsandboxed:

- [`create-hook`](#key-create-hook) - After `sbx create`.
- [`pre-hook`](#key-pre-hook) - Before the command starts.
- [`post-hook`](#key-post-hook) - After the command exits, with
  `$SANDBOX_EXIT_CODE`.
- [`delete-hook`](#key-delete-hook) - Before `sbx delete` removes any files.

They get sbx's environment and the variables above, e.g. to set up a
`git worktree`.  The directory of the config defining the hook is prepended to
`PATH`, so scripts shipped with a template can be called by name:

```yaml
pre-hook: setup.sh
post-hook: cleanup.sh "$SANDBOX_EXIT_CODE"
```

A failing `pre-hook` or `delete-hook` stops the run or the deletion.  sbx
exits with a failing hook's exit code, so a failing `post-hook`'s replaces the
command's.  In a sandbox with
containers, its `pre-hook` and `post-hook` run once, around all containers,
and each container's around its command.  Images have their own
`update-hook`, see [Images](../guides/images.md).
