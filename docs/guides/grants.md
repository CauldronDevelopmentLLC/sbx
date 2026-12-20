# Grants and requests

Let a sandbox ask for more access while it runs, e.g. a directory or a port,
which you approve in a dialog, and manage what was granted.
[Grants](../reference/grants.md) has the complete file format and API.

## Let a sandbox ask

Add a rule with [`request`](#action-request), giving what the sandbox may ask
for.  E.g. for Claude Code, which may need datasets, a camera and a dev
server's port:

```yaml
imports: [claude-code]
use: [_requests]
rules:
  _requests:
    - request:
        bind: [~/datasets]
        dev: [/dev/video*]
        listen-port: [3000-3999]
```

`request` limits what may be asked for:

| Limit | Allows |
|---|---|
| `bind` | Read-only binds of these paths or paths under them |
| `bind-rw` | Read-write binds of these paths or paths under them, or read-only |
| `dev` | Character devices matching these globs |
| `allow-net` | [`allow-net`](#action-allow-net) within these networks, with the port, if one is given |
| `host-port` | [`host-port`](#action-host-port) ports within these ranges |
| `listen-port` | [`listen-port`](#action-listen-port) ports within these ranges |

Rules add to the limits.  `request: all` allows asking for anything but what
is never granted: any path, read-only or read-write, device, network or port.
Then the dialog is the only check.

`allow-net`, `host-port` and `listen-port` need `net: isolated`, the default,
otherwise they are refused.  Some paths are never granted, whatever `request`
says, e.g. `~/.ssh`, shell startup files and any path containing them, such as
`~`, see [Requests](../concepts/security.md#requests).

## How a sandbox asks

The sandbox speaks HTTP on the Unix socket in `$SBX_REQUEST`, e.g. with
`curl`.  `GET /` answers with how to ask:

```sh
curl --unix-socket "$SBX_REQUEST" http://sbx/        # How to ask
curl --unix-socket "$SBX_REQUEST" http://sbx/limits  # What it may ask for
curl --unix-socket "$SBX_REQUEST" http://sbx/ \
  -d '{"bind": {"path": "~/data", "read-write": true}, "reason": "<why>"}'
```

A request is one action, as in the grants file, and an optional reason, shown
to you.  The answer waits for yours: status 200 if granted, 403 if refused,
with JSON saying whether it was granted, when it expires and whether it
applied at once.

AI agents may not know sbx, so a sandbox with `request` also gets
`$SBX_HELP`, which says how to ask:

```text
To ask the user for more access: curl --unix-socket <socket> http://sbx/
```

## The dialog

`sbx-broker` asks on the host's display, naming the sandbox, what it asks
for, as checked, e.g. the resolved path and read-only or read-write, and last
its reason:

- *Deny* - This request, and those waiting for the dialog.
- *Allow permanently* - This request.
- *Deny for N* - Every request, without asking, until the time is up.
- *Allow for N* - This request, the grant expiring then.

N is in minutes, hours or days and defaults to the last one chosen.  The
buttons work only a second after the dialog appears.  Without a display, or
with `x11: trusted`, every request is refused.  See
[Dialogs](../concepts/security.md#dialogs).

A request granted before is granted again without asking.

## Grants apply live

A grant is added to the sandbox's grants file,
`~/.local/share/sbx/grants/<sandbox>.yml`, or `<sandbox>/<container>.yml` for
a container's.  The sandbox's `sbx-broker` applies and revokes grants to
match the file, from the start and within 2 seconds of a change or an
expiry.  The next run applies them from the start.

- A bind is mounted at its resolved path, in a mount point sbx creates if
  needed, which fails under a read-only path.
- Unmounting leaves files the sandbox opened, or copied, with it.
- A revoked `allow-net` stops open connections, which time out.  A revoked
  port closes them.

Only what the sandbox's `request` allows is granted, so narrowing it takes
grants away.  Grants it no longer allows are skipped with a warning, as are
those for paths never granted.  Expired grants are skipped.

:::{warning}
Read-write access to a directory whose files the host executes or trusts,
e.g. a project's build scripts or git hooks, lets the sandbox run code outside
it.
:::

## Manage grants

```sh
sbx grant list [<sandbox>]          # Grants, numbered
sbx grant revoke <sandbox> <n>...   # <sandbox>/<container> for a container's
sbx grant edit <sandbox>
```

`sbx grant list` shows each grant with its sandbox, number, expiry and
reason.
`sbx grant revoke` removes grants by their number, and a running sandbox's
`sbx-broker` revokes them.  `sbx grant edit` opens the grants file in
`$EDITOR`, e.g. to add a grant yourself:

```yaml
grants:
  - bind: {path: ~/datasets/imagenet}
    granted: 2026-12-20 16:02:11
    expires: 2026-12-21 16:02:11
    reason: Training data
  - listen-port: 3000
```

`sbx rename` and `sbx delete` move or delete a sandbox's grants.  See
[`sbx grant`](#cli-grant).
