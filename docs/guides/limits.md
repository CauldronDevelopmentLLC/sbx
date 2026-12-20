# Resource limits

Limit a sandbox's CPU, memory, processes and run time, and report what a run
used.  [`limits`](#action-limits) lists every limit.

## Limit a sandbox

Add a rule with `limits`:

```yaml
imports: [claude-code]
use: [_limits]
rules:
  _limits:
    - limits: {cpu: 2, memory: 8G, swap: 0, pids: 512}
```

This run may use two CPUs' worth of time, 8 GiB of memory, no swap and 512
processes and threads.  Files the run writes to a `tmpfs`, e.g. `/tmp`, count
as memory.  A limit left out is not set, and `max` clears one set by an
earlier rule.  If any limit can't be applied, sbx names the problem and runs
nothing.

Values may be variables, e.g. for a job runner which picks the CPUs and
memory of each job:

```yaml
- limits: {cpuset: $JOB_CPUS, memory: $JOB_MEMORY, swap: 0, pids: 256}
```

## Limit the run time

`time` stops the run after that many seconds, `cpu-time` after that much CPU
time, summed over CPUs and checked once a second:

```yaml
- limits: {time: 3600, grace: 10}
```

To stop a run, sbx sends SIGTERM to its processes and kills those left after
`grace` seconds, 5 by default.  It does the same when it receives SIGTERM or
SIGINT.  The exit code is the command's, or 124 when stopped at a time limit,
like `timeout`.  A run with limits always dies with sbx, as with
`die-with-parent`, even if sbx is killed.

## Requirements

Limits need cgroup v2 and Linux 5.14 or later, for `cgroup.kill`.  Each run
gets its own cgroup, `<parent>/<sandbox>.<pid>`, where `<pid>` is sbx's.
`bwrap` is moved into it before it starts, so nothing in the sandbox escapes
the limits.  pasta, `sbx-portal`, `sbx-x11` and `sbx-broker` stay outside.

Without a parent, see *Services*, systemd moves sbx into a new scope of the
user, with `Delegate=yes`, which becomes the parent.  systemd delegates
`cpu`, `memory` and `pids` to users by default.  `cpuset` needs a `Delegate=`
override of `user@.service`, e.g. in
`/etc/systemd/system/user@.service.d/delegate.conf`:

```ini
[Service]
Delegate=cpu cpuset memory pids
```

`sbx enter` joins the run's cgroup, so it must run in a cgroup it may move
processes from, as sbx must.

In a sandbox with containers, each container's run gets its own cgroup,
`<parent>/<sandbox>.<container>.<pid>`, with its own limits.

## Services

A service, e.g. a job runner, gives sbx a parent cgroup with `--cgroup-parent`
or `$SBX_CGROUP_PARENT`, a path under `/sys/fs/cgroup`:

```sh
sbx run --cgroup-parent /sys/fs/cgroup/jobs.service/sbx job1
```

The parent must be writable, hold no processes and enable the controllers
needed in its `cgroup.subtree_control`.  sbx must be in a cgroup it may move
processes from, e.g. a leaf of the same delegated subtree.  This suits a unit
with `Delegate=yes` which moves itself into a leaf and creates the parent
beside it.

Every sbx using a parent must run in the same PID namespace.  sbx checks PIDs
to find cgroups left by an sbx which was killed, and removes empty ones when
it starts.

## Report usage

`--usage <path>` writes a report when the run ends, to a new file renamed
over `<path>`, so it is never partial.  `<path>` should be where the sandbox
can't write.  It works without `limits` too, and is not supported for a
sandbox with containers.

```sh
sbx run --usage /var/lib/jobs/job1.json job1
```

```json
{"exit": 0,               "stopped": null,
 "wall_ms": 31240,        "cpu_usec": 1632410000,
 "user_usec": 1598220000, "system_usec": 34190000,
 "memory_peak": 6012534784,
 "oom_kills": 0,          "memory_ooms": 0,
 "pids_peak": 41,         "pids_max_hits": 0,
 "limits": {"cpuset": "8-15", "memory": 6442450944}}
```

| Field | Meaning |
|---|---|
| `exit` | The command's exit code, negative for a signal |
| `stopped` | Why sbx stopped the run: `time`, `cpu-time`, `signal`, or `oom` when the command was killed by SIGKILL and the cgroup had an OOM kill.  `null` otherwise |
| `wall_ms` | Wall clock time, in milliseconds |
| `cpu_usec`, `user_usec`, `system_usec` | CPU time from `cpu.stat`, in microseconds |
| `memory_peak` | `memory.peak`, Linux 5.19 or later |
| `oom_kills` | `memory.events` `oom_kill` |
| `memory_ooms` | `memory.events` `oom`, allocations which were about to fail, whether a process was OOM killed or got `ENOMEM` |
| `pids_peak` | `pids.peak`, `null` if the kernel lacks it |
| `pids_max_hits` | `pids.events` `max` |
| `limits` | The limits applied, memory in bytes |
