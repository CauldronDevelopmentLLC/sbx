# Network access

This page chooses a sandbox's network and opens it up where needed: hosts on
your LAN or VPN, services on your computer, servers in the sandbox, proxies
and other sandboxes.  See [Security](../concepts/security.md) for why the
defaults are what they are.

## The default

Each sandbox gets its own network with internet access, through `pasta`.
It cannot reach:

- Private, shared, link-local and multicast ranges, IPv4 and IPv6, so not your
  LAN or VPNs.
- The host's own addresses, so not services listening on your computer.
- The host's abstract Unix sockets.

DNS goes to the host's resolver through `pasta`, even if the resolver is on a
blocked address, e.g. `127.0.0.53`.  The host's firewall is not involved.

:::{note}
Filtering is by address, not hostname.  A VPN which routes public addresses
is reachable.
:::

## Choosing a mode

[net](#action-net) sets the mode, through these rules:

| Mode | Rule | Network |
|---|---|---|
| `isolated` | none, the default | The internet only. |
| `none` | `no-net` | Loopback only. |
| `host` | `host-net` | The host's network: your LAN, services on your computer and the host's abstract Unix sockets, e.g. X11's. |

If several are used, the most permissive wins.  E.g. a tool which needs no
network:

```sh
sbx create fmt -r cli -r no-net clang-format
```

The options below need `isolated`.

## Reaching your LAN or VPN

[allow-net](#action-allow-net) unblocks a network, or one TCP port on it.  E.g.
a VPN's subnet and a LAN host's web server:

```yaml
rules:
  _lan:
    - allow-net: [10.8.0.0/16, 192.168.1.10:8080]
```

Use `[<addr>]:<port>` for an IPv6 address and port.  `allow-net` cannot
unblock the host's own addresses, use `host-port` for those.

## Reaching services on your computer

[host-port](#action-host-port) forwards TCP ports on the sandbox's
`localhost` to the host's, so the sandbox reaches services listening there.
E.g. a database on port 5432:

```yaml
- host-port: 5432
```

Ports may be ranges, e.g. `8000-8010`.  The `cups` rule uses this, with port
631, for printing.

## Serving from the sandbox

[listen-port](#action-listen-port) forwards TCP ports on the host's
`127.0.0.1` to the sandbox.  E.g. for a dev server in the sandbox, opened in
the host's browser at `http://127.0.0.1:3000`:

```yaml
- listen-port: 3000
```

Connections arrive on the sandbox's loopback, so servers bound to `127.0.0.1`
receive them and see them as local.  Anything on the host can connect,
including other sandboxes.

## Between sandboxes

One sandbox listens, the other connects with `host-port`:

```yaml
# The server's sandbox
- listen-port: 8080
```

```yaml
# The client's sandbox
- host-port: 8080
```

Any other sandbox with `host-port: 8080` can connect too.  To link only
sandboxes run together, use [Containers](containers.md), whose
[link](#key-link) is one way and reaches no one else.

## Proxies

The `proxy` rule passes the proxies in sbx's environment, e.g. `http_proxy`,
to the sandbox, and allows connections to them.  For another proxy, use the
[proxy](#action-proxy) action, e.g. for every sandbox in
`~/.config/sbx/local.yml`:

```yaml
use: [_proxy]
rules:
  _proxy:
    - proxy: http://172.16.1.1:3128/
```

A proxy is allowed only on its port, so its URL needs one.  A proxy on the
host's loopback is forwarded as with `host-port`.  Hostnames are resolved when
the sandbox starts.  See [Configuration](../concepts/configuration.md) for
`local.yml`.

## While it runs

A sandbox with [request](#action-request) can ask for `allow-net`, `host-port`
and `listen-port` while it runs, and you approve each in a dialog.  Granted,
they apply at once.  Revoked, a port's connections close and those of an
`allow-net` stop and time out.  See [Grants and requests](grants.md).
