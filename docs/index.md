# sbx

sbx contains untrusted software on Linux: AI agents, packages from `npm` or
`pip`, browsers running untrusted web code, games, editors with third party
extensions or anything else you do not fully trust.

Normally every program you run has full access to your login account.  It can
read `~/.ssh`, alter startup scripts, copy browser data or read your passwords
as you type them.  sbx gives each application only the access it needs: a
private home, the directories you choose, the internet but not your local
network, and a display it cannot use to spy on other applications.  It needs
no root privileges, daemons or OCI container images.

## What it protects against

With the default rules, a program in a sandbox can no longer:

| Threat | How sbx stops or mitigates it |
|---|---|
| Read or alter your files, keys, browser data or startup scripts | Only paths its rules bind are visible.  It gets a private home and read-only system directories. |
| Log keystrokes, capture the screen or inject input | `sbx-x11` hides other applications' input, windows and titles and blocks synthetic input. |
| Read the clipboard, or replace it before you paste | Only right after you paste into the sandbox.  Taking the clipboard needs your input in the sandbox. |
| Attack your LAN, VPN or services on your computer | Its own network with internet access only. |
| Use desktop services, e.g. to start programs | A private D-Bus with portals only.  Files are shared via your file dialog, links and files open in host applications after your choice. |
| Exploit the kernel | A syscall filter removes interfaces rarely needed but often used by exploits.  No capabilities and no new privileges. |
| Attack other processes or inject input into your terminal | Its own process IDs, terminal injection blocked. |
| Listen through the microphone or watch through the camera | Only with the `audio` or `video` rules, which `browser` includes. |

sbx does not stop:

- Use of anything you grant, e.g. sending what it can read to the internet.
- Harm from files a sandbox writes, which are untrusted wherever else they are
  used.
- Kernel, driver, X server or sbx bugs.

See [Security model](concepts/security.md) for each layer and its
limitations.

## Check your exposure now with sbx-probe

Run [`sbx-probe`](guides/probe.md) on your system to see what any program you
run can reach today, e.g. your keys, browser logins, screen and keyboard.  It
needs only Python and curl:

```sh
curl -fsSL https://raw.githubusercontent.com/CauldronDevelopmentLLC/sbx/refs/heads/main/sbx-probe | python3 -
```

## Where to start

[Install](getting-started/install.md) sbx, then make
[your first sandbox](getting-started/first-sandbox.md).  The guides cover
common tasks, e.g. [AI agents](guides/agents.md).

## How it works

Each sandbox is a set of Linux namespaces made with
[bubblewrap](https://github.com/containers/bubblewrap), set up from rules in
a YAML config.  Small helpers on the host give it a filtered X11 display, a
private D-Bus with portals and dialogs which ask you before it gets more
access.  See [How sbx works](concepts/how-it-works.md).

```{toctree}
:caption: Getting started
:maxdepth: 2

getting-started/install
getting-started/first-sandbox
```

```{toctree}
:caption: Guides
:maxdepth: 2

guides/apps
guides/agents
guides/containers
guides/network
guides/grants
guides/ssh-agent
guides/images
guides/limits
guides/probe
```

```{toctree}
:caption: Concepts
:maxdepth: 2

concepts/how-it-works
concepts/configuration
concepts/security
concepts/comparison
```

```{toctree}
:caption: Reference
:maxdepth: 2

reference/cli
reference/config
reference/actions
reference/variables
reference/grants
```

