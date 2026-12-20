# Containers

This page runs several sandboxes together, as one, e.g. a web app's server
and a browser to test it, each isolated from the other except for the ports
you link.

## A server and a browser

Write a template, e.g. `~/.config/sbx/templates/myapp.yml`:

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

Create a sandbox from it and run it:

```sh
sbx create shop1 -t myapp
cd ~/src/shop && sbx run shop1   # Starts both
sbx enter shop1/server           # A shell in the server, while it runs
```

[containers](#key-containers) maps each container's name to a config of its
own.  Every sandbox made from the template gets its own set of containers.

## What each container gets

Each container applies the sandbox's `use` and rules, then its own section.
Its home is `$SANDBOX_BASE/<container>`, under the sandbox's home, and
`$SANDBOX` is `<sandbox>/<container>`, e.g. `shop1/server`.  See
[SANDBOX_BASE](#var-sandbox-base).

Each container has its own network, mounts, processes, D-Bus, X11, portals and
syscall filter.  A container's grants are its own, e.g. `sbx grant list
shop1/server`, see [Grants and requests](grants.md).

## Linking ports

Containers reach each other only through [link](#key-link).  sbx relays
connections to a linked port on the container's `localhost`, IPv4 or IPv6, to
the same port on the linked container's `localhost`.

```yaml
link: {server: [8080, 9000-9010]}
```

Links are one way: above, the browser reaches the server's port 8080, the
server cannot reach the browser, and the server's other ports stay
unreachable.  Both containers need their own network, `net: none` will do,
not `net: host`.  See [Network access](network.md).

## Waiting for a server

[wait-port](#key-wait-port) delays a container until a TCP port on its
`localhost` accepts connections.  A linked port is checked in the linked
container, where the server is.  It fails after 60 seconds, or the timeout
given:

```yaml
wait-port: {port: 8080, timeout: 120}
```

sbx starts the containers in the order listed, but does not wait for one
before starting the next, so use `wait-port` for a container which needs
another's server.

## Changing a template's containers

A sandbox's config may add to a container of its template, with a section of
the same name.  E.g. to give `shop1`'s server a dataset:

```yaml
imports:
  - myapp
containers:
  server:
    use: [_data]
rules:
  _data:
    - bind: ~/datasets/shop
```

## Running and stopping

- When one container exits, the others keep running.  The run ends when all
  have exited, with the first non-zero exit code in their order.
- SIGTERM or SIGINT, e.g. Ctrl+C, stops them all.
- The sandbox's [pre-hook](#key-pre-hook) and [post-hook](#key-post-hook) run
  once, around all containers.  A container's own `pre-hook` and `post-hook`
  run around its command.
- [update](#cli-update) updates the images of all containers.
- `sbx run`'s `--command`, `--usage` and arguments are not supported.
