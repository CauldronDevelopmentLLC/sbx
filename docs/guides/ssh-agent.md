# SSH keys

Let a sandbox use chosen keys of your ssh-agent, e.g. to push with `git`,
without exposing `~/.ssh` or your other keys.  You approve each signature in
a dialog.

## Offer a key

Add a rule with [`ssh-agent`](#action-ssh-agent), listing the keys to offer,
each by its public key file or its fingerprint, e.g. `SHA256:…` from
`ssh-add -l`:

```yaml
imports: [claude-code]
use: [_ssh]
rules:
  _ssh:
    - ssh-agent: [~/.ssh/github.pub]
```

The key must be loaded in the host's agent, `ssh-add ~/.ssh/github`.  In the
sandbox, `SSH_AUTH_SOCK` points to `$XDG_RUNTIME_DIR/ssh-agent`, served by
`sbx-broker`, so `ssh` and `git` use it as usual:

```sh
git push git@github.com:me/project.git
```

Rules add to the keys on offer.  The sandbox may list and sign with those, but
not add, remove or lock keys.  It never sees other keys, and their sign
requests are refused without asking.  A key not in the host's agent is noted
in `broker.log`, in `$XDG_RUNTIME_DIR/sbx/<sandbox>/`.

The server must be reachable, e.g. one on your LAN needs
[`allow-net`](#action-allow-net), see [Network](network.md).

## Approve signatures

Each signature needs approval in a dialog on the host's display, which names
the sandbox, the key and, if known, the server:

- *Deny* or *Allow once* - This request.
- *Deny for N* or *Allow all for N* - Every key on offer and every server,
  without asking, until the time is up.

N is in minutes, hours or days and defaults to the last one chosen.  The
server is named only if the host's agent verified the session it is for and
its key is in `~/.ssh/known_hosts` or `/etc/ssh/ssh_known_hosts`, not hashed.
Otherwise the dialog shows the server key's fingerprint, if the session was
verified.

:::{warning}
An approved signature lets the sandbox log in and do anything the key allows
on that server.  Offer keys which allow little, e.g. a deploy key for one
repository.
:::

## When it is refused

- Without `SSH_AUTH_SOCK`, `ssh-agent` is skipped with a warning.
- Without a display, signing is refused, with a warning.
- With `x11: trusted` signing is refused, since the sandbox could answer the
  dialog.

See [SSH agent](../concepts/security.md#ssh-agent) and
[Dialogs](../concepts/security.md#dialogs) for how this is enforced.
