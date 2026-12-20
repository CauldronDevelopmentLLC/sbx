# Your first sandbox

This page creates a sandbox running a shell, looks at what it can and cannot
see, then gives it a project directory.

## Create and run

Create a sandbox named `demo`:

```sh
sbx create demo
```

Without a template, [create](#cli-create) uses `default`, which runs `bash`
with a private home.  The new sandbox's config is
`~/.config/sbx/containers/demo/config.yml`.  [show](#cli-show) prints it:

```sh
$ sbx show demo
imports:
  - default
```

Run it from a project directory:

```sh
cd ~/src/project
sbx run demo
```

You get a shell in the sandbox.  On Debian, the prompt shows the sandbox's
name.  Exit the shell to end the run.  [run](#cli-run) returns the command's
exit code.

## What sbx did

Look around in the sandbox's shell:

```sh
ls -a ~             # A private home, not yours
ls ~/.ssh           # Not there
ls ~/src/project    # Not there either
ls /usr/bin         # The host's programs, read-only
```

- **Home**: the sandbox has its own home, at the same path as yours.  It was
  filled from `/etc/skel` on the first run and lives on the host in
  `~/.local/share/sbx/containers/demo`.  Your own files are not visible.
- **System**: the host's `/etc` and most of `/usr` are there, read-only.
  `/tmp` is private and empty.
- **Current directory**: not bound.  The `default` template gives the sandbox
  no access to your files.
- **Network**: the sandbox has the internet, but not your local network, VPNs
  or services on your computer.  See [Network access](../guides/network.md).
- **Processes**: the sandbox sees only its own.

The sandbox applies the rules `default` uses, `common` and `private-home`,
defined in the `global` template.  `sbx list-rules` lists the rules and what
each does.  See [Configuration](../concepts/configuration.md) for how configs,
templates and rules fit together.

## Give it a directory

Edit the config with [edit](#cli-edit), which opens it in `$EDITOR`:

```sh
sbx edit demo
```

Add a rule binding the project directory read-write, with the
[bind](#action-bind) action:

```yaml
imports:
  - default
use: [_project]
rules:
  _project:
    - Read-write access to the project.
    - bind: {path: ~/src/project, read-write: true}
```

[use](#key-use) adds rules to those the template uses.  [rules](#key-rules)
defines them, each a list of actions.  A rule whose name starts with `_` is
private to this config.  Its first item, if a string, is its description.

Run it again:

```sh
cd ~/src/project
sbx run demo
ls ~/src/project    # Now there, and writable
```

To bind whatever directory `sbx run` is started in, use the `cwd` rule
instead, `use: [cwd]`.

## Run a command

Arguments after `--` are passed to the sandbox's command.  For `demo`, whose
command is `bash`:

```sh
sbx run demo -- -c 'ls -a ~'
```

To create a sandbox for one program, give its command and rules.  With `-r`
and no template, only the rules given apply.  E.g. `npm` with only the current
directory:

```sh
sbx create npm -r cli npm
cd ~/src/project && sbx run npm install
```

## Other commands

```sh
sbx list              # Sandboxes
sbx ps                # Running sandboxes, with their PIDs
sbx enter demo        # A shell in demo, while it runs
sbx rename demo work  # Renames its config, home and grants
sbx delete demo       # Deletes its config, home and grants, after asking
```

[enter](#cli-enter) runs a login shell, or a command, in a running sandbox,
with the same restrictions as its processes.  If several instances run, give a
PID from `sbx ps`.  See the [CLI reference](../reference/cli.md) for all
commands.

## Next

- [Browsers and desktop apps](../guides/apps.md), from the templates shipped
  with sbx.
- [AI agents and developer tools](../guides/agents.md).
- [Network access](../guides/network.md).
