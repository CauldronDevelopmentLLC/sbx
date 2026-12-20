# See what a program can reach

`sbx-probe` shows what a malicious program could reach or do if it ran where
the probe runs, as your user.  Run it on the host, then in a sandbox, to
compare.

It is installed with sbx.  To try it first, it needs only Python and curl:

```sh
curl -fsSL https://raw.githubusercontent.com/CauldronDevelopmentLLC/sbx/refs/heads/main/sbx-probe | python3 -
```

```sh
sbx-probe
sbx run -C python3 <name> - < "$(command -v sbx-probe)"
sbx enter <name> -- python3 - < "$(command -v sbx-probe)"
```

The first checks your system as it is.  The second runs it in a sandbox in
place of its command, read by `python3` from its input, since sandboxes may
not see where it is installed.  The third
runs it in a running sandbox, with the access granted to it while it runs.
The same works for containers, e.g. `docker run -i --rm <image> python3 - <
"$(command -v sbx-probe)"`.  `--json` prints the findings as JSON, e.g.
`sbx run -C python3 <name> -- - --json < ...`.

## What it checks

| Section | Checks |
|---|---|
| Where | Whether it runs in a sandbox or container, where the home comes from, host directories bound in. |
| Files | SSH and GPG keys, browser and app cookies and saved passwords, password stores, cloud and developer credentials, histories, secrets in the environment, documents, other users' homes. |
| Persistence | Writable shell startup files, autostart entries, systemd user units, SSH and git config, directories in `$PATH`. |
| Agents and sockets | ssh-agent, gpg-agent, Docker and Podman, the D-Bus session and system buses, the systemd user manager. |
| Desktop | X11: other windows' titles, screen capture, input injection and recording, the clipboard.  Wayland's privileged protocols.  Audio, so the microphone. |
| Processes | Your other processes, debugging them, typing into the terminal. |
| Network | Abstract sockets, the internet, the LAN's gateway, cloud metadata, local services. |
| Kernel and devices | Groups such as `docker`, setuid programs, capabilities, the syscall filter, user namespaces, io_uring, bpf, userfaultfd, cameras, microphones, input devices, disks. |

## Reading the report

Each finding has a mark:

- `!` exposed: reachable, and the host's.
- `~` the sandbox's own: reachable, but a copy in the sandbox, e.g. a key in
  its private home or a startup file which runs only in the sandbox.
- `-` not found or blocked.
- No mark: information, e.g. the network's interfaces.

A program in a sandbox sees the sandbox's home at your home's path.  Software
which does not know it is in a sandbox, e.g. an AI agent, may report your home
as exposed.  `sbx-probe` tells them apart by mounts: a path the sandbox binds
from elsewhere, e.g. a private home under `~/.local/share/sbx`, is the
sandbox's own.  So is a sandbox's own `tmpfs`.  A host path bound at its own
path is the host's.

What is the sandbox's own may still be worth stealing, e.g. an agent's
credentials in its private home.

## What it does

It reads, and writes nothing.  It shows counts, sizes, ages and the names of
applications, never secrets.  It connects only to local and LAN addresses, to
see if they answer.  On local sockets it asks ssh-agent and D-Bus for their
lists of keys and names, X11 for windows' titles, the clipboard's size and a
pixel of the screen, Wayland for its interfaces and Docker or Podman for a
ping.  It tries kernel interfaces in a child process, with invalid arguments.

## Limitations

- It checks known places, not everything a program could find.
- In a sandbox, it cannot see what the host has but the sandbox hides.
- Origins are judged by mounts and can be wrong, e.g. for unusual layouts.
- A filtered service, e.g. `sbx-x11`, may answer a probe but refuse more.
