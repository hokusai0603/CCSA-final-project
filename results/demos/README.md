# Demo results

One JSON file per run of `make demo-<n>`, in `demo-<n>/<UTC time>-official.json` (written by `scripts/demo-lib.sh`):

- `official` / `preflight` / `dirty`: a run is official only if `scripts/preflight.sh --measure` passed (R4) and it ran from a clean commit: no uncommitted change to tracked files, no app image with a `-dirty` tag (`dirty` says which, else empty). Otherwise the demo stops, unless `DEMO_UNOFFICIAL=1`. Those rehearsals are written as `-unofficial.json` and git-ignored.
- `clockDriftMs`: how far the wall clock moved against the monotonic clock during the run. Over 500 ms the clock was stepped, so the demo's times are off by the step; such a run is marked unofficial at its end. Seen on a WSL 2 host: ~1.44 s back every ~30 s. On the lab host: under 1 ms in 90 s.
- `commit`, `image`, `namespace`, `hostLoad` (1-minute load average at start and end), `durationS`.
- `host`: the kind of machine that ran it (`cpuModel`, `cpus`, `memGiB`, `os`, `kernel`, `cgroup`), so a result shows whether it came from the measurement machine. Hardware and OS only: no hostname, user or address. Results written before 2026-12-11 do not have it.
- `metrics`: the measured numbers (value + unit).
- Every demo but demo 1 starts with the autoscalers at rest (game-server HPA and KEDA's ai-inference HPA at their minimum, last scaled ≥ 60 s ago; `settle_wait_s` is how long it waited, since 2026-12-11). Otherwise demos run back to back start while the previous one's scale-in is still under way, and its `reconnect`s land in the next demo.
- `checks`: each success criterion from `docs/demo-scenarios.md`, with pass/fail and detail.

Only official runs on the measurement machine count for `docs/goals.md` (median of ≥ 3 runs, P3-5).

The official runs of demos 3, 6 and 9 from 2026-12-10 ran on another host (Ubuntu 20.04, cgroup v1), not the measurement machine (Ubuntu 22.04, cgroup v2). They are kept as rehearsals; `docs/goals.md` takes the re-runs on the measurement machine (agreed in PR #6).

On the measurement machine, 2026-12-11: a first series (commit e2939ed, 7 runs) was stopped because demos ran back to back without waiting for the autoscalers (demo 9 failed one check: a game-server scale-in during the AI outage; roadmap P3-4). The second series (commit 24dead3, every demo 3 times, 30 of 30 runs passed every check) is the one in `docs/goals.md`.
