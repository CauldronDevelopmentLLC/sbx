# Grants file and request API

The format of grants files, how grants apply, what is never granted, and the
HTTP API a sandbox with [`request`](#action-request) asks for grants on.  For
a walk through, see [Grants and requests](../guides/grants.md).

A grant adds access to a sandbox, or a container, beyond its config.  It is
granted by the user, in a dialog, when the sandbox asks, or written to the
grants file by hand.  Only sandboxes with `request` get grants.

(grants-file)=
## Grants file

`~/.local/share/sbx/grants/<sandbox>.yml`, or `<sandbox>/<container>.yml` for
a container, where no sandbox can reach it.  `grants` is a list, each item
one action with optional keys:

```yaml
grants:
  - bind: {path: /home/me/datasets}
    granted: 2026-12-20 16:02:11
    expires: 2026-12-21 16:02:11
    reason: Training data
  - bind: {path: /home/me/src/site, read-write: true}
  - bind: {path: /dev/video0, dev: true}
  - allow-net: 10.8.0.0/16
  - listen-port: 3000
```

| Key       | Value                                                       |
|-----------|-------------------------------------------------------------|
| `granted` | When it was granted.                                        |
| `expires` | When it expires, local time, `YYYY-MM-DD HH:MM:SS`.  Never if left out. |
| `reason`  | Why the sandbox asked.                                      |

These actions can be granted:

| Action                                    | Grants                          |
|-------------------------------------------|---------------------------------|
| `bind: {path: <path>}`                    | Read-only access to a path, at the same path. |
| `bind: {path: <path>, read-write: true}`  | Read-write access.              |
| `bind: {path: <device>, dev: true}`       | A character device.             |
| `allow-net: <net>`                        | A network or one TCP port, as [`allow-net`](#action-allow-net). |
| `host-port: <ports>`                      | The host's `localhost` ports on the sandbox's, as [`host-port`](#action-host-port). |
| `listen-port: <ports>`                    | The sandbox's ports on the host's `127.0.0.1`, as [`listen-port`](#action-listen-port). |

Paths are absolute or start with `~`, the host's home.  `allow-net`,
`host-port` and `listen-port` need `net: isolated`, the default.

`sbx-broker` adds a grant when the user allows a request.  [`sbx
grant`](#cli-grant) lists, revokes and edits grants.  [`sbx
rename`](#cli-rename) and [`sbx delete`](#cli-delete) move or delete them.

## How grants apply

- Only what the sandbox's `request` limits allow is granted, so narrowing
  them takes grants away.  Grants beyond them, or of what is [never
  granted](#never-granted), are skipped with a warning.  Expired grants are
  skipped.
- Paths are resolved, symlinks included, before they are checked and bound.
  A bind is mounted at its resolved path, in a mount point sbx creates if
  needed, which fails under a read-only path.
- When the sandbox starts, binds are bound with the rest of its mounts and
  `sbx-broker` applies the others before `bwrap` starts.
- While it runs, `sbx-broker` applies and revokes grants to match the grants
  file, when it grants a request and within 2 seconds of a change or an
  expiry, e.g. [`sbx grant revoke`](#cli-grant-revoke).
- `allow-net` adds an `ip rule` in the sandbox's own network.  `sbx-broker`
  relays granted ports itself, `host-port` from the sandbox's `localhost`,
  `listen-port` from the host's `127.0.0.1`.
- Revoking a bind unmounts it, which leaves files the sandbox opened, or
  copied, with it.  A revoked `allow-net` stops open connections, which time
  out, and a revoked port closes them.

(never-granted)=
## Never granted

These paths, any path in one of them and any path containing one, e.g. `~`
or `/`, are never granted, whatever `request` says:

- sbx's config and data, `~/.config/sbx` and `~/.local/share/sbx`.
- `$XDG_RUNTIME_DIR`, `/proc` and `/sys`.
- `~/.ssh`, `~/.gnupg`, `~/.config/autostart` and `~/.config/systemd`.
- Shell startup files: `~/.profile`, `~/.bashrc`, `~/.bash_profile`,
  `~/.bash_login`, `~/.bash_logout`, `~/.zshenv`, `~/.zshrc`, `~/.zprofile`
  and `~/.zlogin`.
- Container engine sockets: `/run/docker.sock`, `/var/run/docker.sock`,
  `/run/podman` and `/run/containerd`.
- `/dev/uinput`, `/dev/mem`, `/dev/kmem`, `/dev/port`, `/dev/console`,
  `/dev/tty*` and `/dev/vcs*`.

(request-api)=
## Request API

A sandbox with [`request`](#action-request) asks for grants over HTTP, on a
Unix socket of its own, [`$SBX_REQUEST`](#var-sbx-request), served by its
`sbx-broker` on the host.  [`$SBX_HELP`](#var-sbx-help) tells agents how.
Any host name will do, e.g. `http://sbx/`.

```sh
curl --unix-socket "$SBX_REQUEST" http://sbx/        # How to ask
curl --unix-socket "$SBX_REQUEST" http://sbx/limits  # What it may ask for
curl --unix-socket "$SBX_REQUEST" http://sbx/ \
  -d '{"bind": {"path": "~/data"}, "reason": "Training data"}'
```

| Request       | Reply                                                     |
|---------------|-----------------------------------------------------------|
| `GET /`       | How to ask, as text.                                      |
| `GET /limits` | The `request` limits, as JSON, e.g. `{"bind": ["/home/me/datasets"], "listen-port": ["3000-3999"]}`. |
| `POST /`      | Ask for a grant.                                          |

A request's body is a JSON object, at most 4096 bytes: one action, as in the
[grants file](#grants-file), and an optional `"reason"` string, shown to the
user and saved with the grant.  Control characters in the reason become
spaces and only its first 500 characters are kept.

The reply waits for the user's answer.  It is JSON:

| Status | Body                                                         |
|--------|--------------------------------------------------------------|
| 200    | `{"granted": true, "expires": <time or null>, "live": <bool>}`.  `live` is whether it is applied in the running sandbox now. |
| 403    | `{"granted": false, "error": "<why>"}`: denied, or refused without asking. |
| 400    | `{"granted": false, "error": "Invalid request: <why>"}`: not JSON, or not one action and a reason. |
| 404    | `{"granted": false, "error": "See GET /"}`: another method or path. |

A request granted before, and not expired, is granted without asking.
Refused without asking are requests beyond the `request` limits, for what is
never granted, for network grants without `net: isolated`, and all requests
without a display, with `x11: trusted`, or after *Deny for N*.  Others are
asked in a dialog on the host, one at a time:

| Answer               | Effect                                            |
|----------------------|---------------------------------------------------|
| *Deny*               | Refuses this request and those waiting for the dialog. |
| *Allow permanently*  | Grants it, without `expires`.                     |
| *Deny for N*         | Refuses every request, without asking, for N minutes, hours or days. |
| *Allow for N*        | Grants it, expiring after N minutes, hours or days. |

N defaults to the last one chosen, 10 minutes at first.  The buttons work
only a second after the dialog appears.
