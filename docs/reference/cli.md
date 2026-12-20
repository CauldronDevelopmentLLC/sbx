# Command line

Every `sbx` command and option, alphabetically.  `sbx <command> --help` shows
a command's usage.

    sbx [-h] [--verbose] <command> ...

| Option            | Effect                                              |
|-------------------|-----------------------------------------------------|
| `--verbose`, `-v` | Log what sbx does, e.g. configs loaded, rules applied and the `bwrap` command line.  Before the command, e.g. `sbx -v run npm`. |
| `-h`, `--help`    | Show help and exit.                                 |

Arguments for the sandbox's command which start with `-` follow `--`, e.g.
`sbx run npm -- --help`.

(cli-create)=
## `create`

    sbx create [-t <template>] [-r <rule>]... <name> [<command>...]

Create a sandbox: a config, `~/.config/sbx/containers/<name>/config.yml`,
which imports the template, with the rules and command given, then run its
[`create-hook`](#key-create-hook).  Fails if the sandbox exists.  It has no
home until a rule creates one, e.g. `private-home` on the first run.

| Option                    | Effect                                      |
|---------------------------|---------------------------------------------|
| `--template`, `-t <template>` | The template to import, a name, see [`imports`](#key-imports), or a path.  `default` without `-t` or `-r`, `global`, the rules only, with only `-r`. |
| `--rule`, `-r <rule>`     | A rule to apply, added to `use`.  May be repeated. |
| `<command>...`            | The command, added as `command`, else the template's. |

```sh
sbx create claude -t claude-code
sbx create firefox -r browser -r firefox -r private-home firefox
sbx create npm -r cli npm
```

The second writes:

```yaml
imports:
  - global
use:
  - browser
  - firefox
  - private-home
command:
  - firefox
```

(cli-delete)=
## `delete`

    sbx delete [-f] <name>

Run the sandbox's [`delete-hook`](#key-delete-hook), then, once confirmed,
delete its config directory, home and grants, its containers' included.

| Option          | Effect                |
|-----------------|-----------------------|
| `--force`, `-f` | Delete without asking. |

(cli-edit)=
## `edit`

    sbx edit <name>

Edit the sandbox's `config.yml` with `$EDITOR`, `vi` by default.

(cli-enter)=
## `enter`

    sbx enter <target> [-- <command>...]

Run a login shell, or the command, in a running sandbox, on the current
terminal, with the same restrictions as the sandbox's processes: its
namespaces, environment, seccomp filter and cgroup, without capabilities.  It
needs no privileges.  It starts in the sandbox command's working directory.
`<target>` is a sandbox's name, `<sandbox>/<container>` for a container, or,
if several instances are running, a PID from [`sbx ps`](#cli-ps).  Exits with
the shell's exit code.

```sh
sbx enter claude
sbx enter shop1/server -- npm test
```

(cli-grant)=
## `grant`

    sbx grant list [<target>]
    sbx grant revoke <target> <n>...
    sbx grant edit <target>

Show and change what sandboxes were granted, beyond their config, see
[Grants file and request API](grants.md).  `<target>` is a sandbox's name, or
`<sandbox>/<container>` for a container's grants.  A running sandbox applies
changes within 2 seconds.

(cli-grant-list)=
### `grant list`

List grants, numbered per sandbox or container, with when they expire,
`never`, `expired` or a time, and why they were asked for.  Without a target,
every sandbox's, with a sandbox, its own and its containers'.

```console
$ sbx grant list
SANDBOX N EXPIRES          GRANT                           REASON
ml      1 2026-12-21 16:02 bind: {path: /home/me/datasets} Training data
ml      2 never            listen-port: 3000
```

(cli-grant-revoke)=
### `grant revoke`

Remove grants by their `N` in `sbx grant list`.

```sh
sbx grant revoke ml 1 2
```

(cli-grant-edit)=
### `grant edit`

Edit the target's grants file with `$EDITOR`, `vi` by default, creating it if
the sandbox exists.

(cli-help)=
## `help`

    sbx help

Show help, as `sbx --help`, and exit with 1.  So does `sbx` alone.

(cli-image)=
## `image`

    sbx image update <name>...
    sbx image list
    sbx image delete [-f] <name>...

Manage images, see [Images and updates](../guides/images.md).

(cli-image-delete)=
### `image delete`

Delete installed images, in `~/.local/share/sbx/images`, once confirmed,
keeping their definitions.  Fails if a running sandbox uses one.

| Option          | Effect                |
|-----------------|-----------------------|
| `--force`, `-f` | Delete without asking. |

(cli-image-list)=
### `image list`

List images, installed or defined: name, current version, `-` if not
installed, and definition, `-` if none.

(cli-image-update)=
### `image update`

Install or update the images given, one after another, by running their
[`update-hook`](#key-update-hook).  Stops at the first which fails, exiting
with its exit code.

```sh
sbx image update brave-browser
```

(cli-list)=
## `list`

    sbx list

List sandboxes, by name.

(cli-list-rules)=
## `list-rules`

    sbx list-rules [-c <config>]

List the rules a config and `local.yml` define, with their help and the rules
each uses.  Private rules, `_<name>`, are not listed.

| Option                  | Effect                                        |
|-------------------------|-----------------------------------------------|
| `--config`, `-c <config>` | A template's name or a config's path, `global` by default. |

(cli-ps)=
## `ps`

    sbx ps

List running sandboxes and containers, with the PID of each's init process.
Only those with their own PID namespace are listed, e.g. those using
`common`.

```console
$ sbx ps
PID    SANDBOX
412233 claude
412901 shop1/browser
412870 shop1/server
```

(cli-rename)=
## `rename`

    sbx rename <name> <new-name>

Rename a sandbox's config, home and grants.  Fails if it is running or the
new name is taken.  The new name may not be empty, contain `/` or start with
`.`.  Files shared with it through the file dialog are not carried over.

(cli-run)=
## `run`

    sbx run [-C <command>] [--cgroup-parent <path>] [--usage <path>]
            <name> [<arg>...]

Run a sandbox: its [`pre-hook`](#key-pre-hook), its command in the sandbox,
then its [`post-hook`](#key-post-hook).  Exits with the command's exit code,
124 if stopped at a time limit, or the exit code of a hook which failed.

| Option                    | Effect                                      |
|---------------------------|---------------------------------------------|
| `--command`, `-C <command>` | Run this program instead of the config's `command`. |
| `--cgroup-parent <path>`  | The cgroup to create the run's cgroup in, for [`limits`](#action-limits).  `$SBX_CGROUP_PARENT` by default, else a new systemd scope. |
| `--usage <path>`          | Write the run's resource usage to this file as JSON, see [`limits`](#action-limits). |
| `<arg>...`                | Arguments appended to the command.          |

With [`containers`](#key-containers), `--command`, `--usage` and arguments
are not supported.

```sh
sbx run npm install
sbx run npm -- --version
sbx run --usage /var/lib/jobs/42.json job
```

(cli-show)=
## `show`

    sbx show <name>

Print the sandbox's `config.yml`.

(cli-template)=
## `template`

    sbx template [-f] <name> <template>

Save a sandbox as a template, `~/.config/sbx/templates/<template>`: a copy of
its config directory, with any scripts.  If the sandbox has a home, it is
saved as a new version of the image `<template>`, and the template's
[`home`](#key-home) is set to it, so new sandboxes made from it start with a
copy.  The previous version and those running sandboxes use are kept.  Fails
if the image exists and is not the image of the template being replaced.

| Option          | Effect                                   |
|-----------------|------------------------------------------|
| `--force`, `-f` | Replace the template if it exists.       |

```sh
sbx template code my-code
sbx create code2 -t my-code
```

(cli-update)=
## `update`

    sbx update <name>

Update the images the sandbox's rules bind which have a definition, e.g. the
program a template installed, its containers' included.  Fails if there are
none.  Runs each [`update-hook`](#key-update-hook) as
[`sbx image update`](#cli-image-update) does.
