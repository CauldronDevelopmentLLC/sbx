# AI agents and developer tools

This page runs AI coding agents, package managers and other developer tools
with access to one project directory, and lets an agent ask for more.

## Claude Code

```sh
sbx create claude -t claude-code
cd ~/src/project && sbx run claude
```

The first run downloads and verifies Claude Code.  The agent sees:

- The directory you run it from, read-write, through the `cwd` rule.
- Its own home, where its credentials and settings stay.  Log in once.
- The host's `/etc` and most of `/usr`, read-only.
- The internet, but not your local network or services on your computer.

It does not see your home, SSH keys or other projects.  One sandbox serves
every project: run it from the project's directory.

Arguments after `--` go to `claude`:

```sh
sbx run claude -- --help
```

The install is shared by all sandboxes made from the template and read-only.
Its auto-updater is off.  Update it with:

```sh
sbx update claude
```

The template is small:

```yaml
use: [cli, private-home, _local]
command: [/opt/claude-code/claude]
imports: [global]
rules:
  _local:
    - The shared Claude Code install, read-only.
    - bind: {image: claude-code, dst: /opt/claude-code}
    - env: {DISABLE_AUTOUPDATER: 1} # Updated with "sbx update"
```

`cli` is `common`, `data-home` and `cwd`.  See [Images](images.md) to install
another agent the same way.

## Package managers

Run a package manager with only the current directory, so install scripts of
the packages cannot reach the rest of your files:

```sh
sbx create npm -r cli npm
cd ~/src/project && sbx run npm install
```

Arguments are passed to `npm`, options after `--`, e.g. `sbx run npm --
--help`.

For a shell with the project and a private home, e.g. for `pip` in a virtual
environment, or several tools:

```sh
sbx create dev -r cli -r private-home bash
cd ~/src/project && sbx run dev
```

## Giving more access

Add access to the sandbox's config with [edit](#cli-edit).  E.g. a dataset,
read-only, and a dev server reachable from the host's browser at
`http://127.0.0.1:3000`:

```yaml
imports:
  - claude-code
use: [_extra]
rules:
  _extra:
    - bind: ~/datasets/imagenet
    - listen-port: 3000
```

See [bind](#action-bind), [listen-port](#action-listen-port) and
[Network access](network.md).  For SSH keys, e.g. to push with `git`, see
[SSH keys](ssh-agent.md).  To cap CPU, memory or run time, see
[Resource limits](limits.md).

## Letting the agent ask

With [request](#action-request), the agent can ask for access while it runs,
and you approve each request in a dialog:

```yaml
imports:
  - claude-code
use: [_ask]
rules:
  _ask:
    - request:
        bind: [~/datasets]
        listen-port: [3000-3999]
```

The sandbox then has [SBX_HELP](#var-sbx-help), which tells an agent that does not know sbx
how to ask:

```text
To ask the user for more access: curl --unix-socket <socket> http://sbx/
```

`request: all` lets it ask for anything but what is never granted, so the
dialog is the only check.  See [Grants and requests](grants.md).

:::{warning}
Files a sandbox writes are untrusted wherever else they are used.  An agent
which can write a project can change its build scripts, git hooks or editor
settings, which run code outside the sandbox when you use them.  Review its
changes before you run them on the host.
:::
