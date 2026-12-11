# Project Goals

The project is graded on whether we can **manage Kubernetes and operate a live game service**, not on player count. Every goal below is measurable and maps to at least one demo scenario (`demo-scenarios.md`). Results go in the table at the bottom once measured.

## G1 — Cluster management
- Whole system deploys with one command (`make deploy ENV=dev`) on a fresh cluster.
- Separate `dev` and `prod` namespaces from the same chart with different values.
- Config in ConfigMaps, credentials in Secrets; Redis and PostgreSQL run as StatefulSets with PersistentVolumes and survive pod restarts without data loss.
- **Target:** a bad release is rolled back (`helm rollback`) and healthy in **< 60 s**.

## G2 — Stability & self-healing
- **Target:** a deleted game-server pod is replaced and Ready in **< 30 s**.
- **Target:** affected players reconnect automatically in **< 5 s** with **0 lost strokes**.
- **Target:** with all AI pods down, drawing/chat keep working, the timer pauses, and no points are lost.
- **Target:** when a whole node fails, its pods are replaced and Ready in **< 90 s**, and the AI circuit never opens (N+1 capacity, ADR-008).

## G3 — Zero-downtime operations
- **Target:** a rolling update of game-server during active play causes **0 interrupted rounds** (`drawguess_rounds_interrupted_total` unchanged).
- **Target:** `kubectl drain` of a node keeps at least `minAvailable` pods serving at all times (PDB).

## G4 — Elasticity
The game is small; autoscaling is here to prove the system *adapts*, and to control cost.
- **Target:** a k6 run with **200 simulated players** scales game-server out (HPA) and back in after the load stops, while stroke fan-out p99 stays **< 150 ms**.
- **Target:** KEDA scales ai-inference on queue backlog; in the `idle` profile it scales to 0 and we measure the **cold-start time** of the first guess.

## G5 — Observability
- Grafana dashboard showing: connections, active rooms, stroke fan-out p99, AI queue pending, AI inference p99, pod counts per deployment, AI circuit state.
- Alerts (PrometheusRule):
  - `AIUnavailable`: `drawguess_ai_circuit_open == 1` for 30 s
  - `AIQueueBacklog`: `max(drawguess_ai_queue_pending) > 20` for 1 m
  - `HighFanoutLatency`: stroke fan-out p99 > 150 ms for 2 m
  - `PodCrashLooping`: restarts increasing
- **Target:** an alert fires **< 1 min** after the corresponding failure is injected.

## Out of scope (documented as future work)
- Real multi-region / multi-AZ cloud deployment (we simulate zones with node labels).
- CDN in front of the frontend.
- Managed / HA Redis and PostgreSQL.
- Accounts and authentication beyond a nickname.

## Measured results (fill in after Phase 3)

| Goal | Metric | Target | Measured | Evidence (screenshot / log) |
|---|---|---|---|---|
| G1 | one-command deploy (demo 1) | `make deploy ENV=dev` brings every component up | **On a fresh cluster: 31.7 s** for `make deploy ENV=dev` (helm `--wait`; 31.7 / 33.3 / 30.1 s; Redis and PostgreSQL pulled into the nodes through the image cache, the app images imported by `make build`); frontend Ready first, all game-servers ~30 s; 10 players joined over `/ws` and played; 9/9 checks each. Whole bring-up from nothing (`cluster-up`, `monitoring`, `keda`, `build` with the Docker cache, `deploy`): **3.7 min** (223 / 197 / 255 s); the game alone (`cluster-up`, `build`, `deploy`): 112 s. Into a new namespace of a running cluster (images already there): 17.8 s (17.7 / 17.8 / 19.6 s). 3 official runs each on the measurement machine (2026-12-11) | `results/demos/demo-1/20261211T120107Z-official.json`, `…T120445Z…`, `…T120928Z…` (fresh cluster), `results/bringup/20261211-fresh-cluster.tsv`; `…T092319Z…`, `…T095424Z…`, `…T102412Z…` (running cluster) |
| G1 | rollback to healthy | < 60 s | **9.0 s** from `helm rollback` to healthy: game-server rollout complete, no pod of the bad release left (8.7 / 10.6 / 9.0 s). The bad release (readiness never passes) was out for 30 s: never Ready nor an endpoint, **0 probe outages** during it and after the rollback, drill **0 lost strokes** (2002–2179 confirmed; in 1 run 4 strokes drawn while a drill player was reconnecting were dropped because their round had ended meanwhile, by design). Demo 8; Medians of 3 official runs on the measurement machine (2026-12-11, commit and images 24dead3), 14/14 checks each | `results/demos/demo-8/20261211T093002Z-official.json`, `…T100100Z…`, `…T103042Z…` |
| G2 | pod replaced & Ready | < 30 s | **2.6 s** from deleting the game-server pod that owned a drill room mid-round to its replacement Ready (2.6 / 2.7 / 2.6 s); all game-servers Ready after 6.5 s. Demo 2; Medians of 3 official runs on the measurement machine (2026-12-11, commit and images 24dead3), 9/9 checks each | `results/demos/demo-2/20261211T092433Z-official.json`, `…T095537Z…`, `…T102527Z…` |
| G2 | player reconnect | < 5 s, 0 lost strokes | **pass ×3.** Demo 2: the 10 affected probe players reconnected **≤ 492 ms** after detecting the failure in every run (slowest per run 400 / 492 / 470 ms), drill players back to the room state ≤ 376 ms; **0 lost strokes** (0 duplicate / 0 missing / 0 lost of 1392–1420 confirmed). Every other disruption also stayed < 5 s: rolling update ≤ 512 ms (demo 4), drain ≤ 476 ms (demo 7), node failure ≤ 4.9 s (demo 10, row below). Medians of 3 official runs on the measurement machine (2026-12-11, commit and images 24dead3), 9/9 checks each | `results/demos/demo-2/20261211T092433Z-official.json`, `…T095537Z…`, `…T102527Z…` |
| G2 | node failure: replacements Ready | < 90 s, AI circuit stays closed | **63.9 s** from stopping an agent node (no drain; the one with a game-server and a CoreDNS replica) until every Deployment was back at full strength (68.0 / 63.9 / 63.7 s; node `NotReady` after 46.5 s); **AI circuit never opened** (max 0). The 14–16 affected players reconnected ≤ 4.7 / 4.9 / 4.9 s after detecting the failure: under 5 s, but with little margin (k3d's load balancer keeps sending new connections to the dead node, P3-4); longest gap a player saw, detection included: 7.7 s. Demo 10; Medians of 3 official runs on the measurement machine (2026-12-11, commit and images 24dead3), 6/6 checks each | `results/demos/demo-10/20261211T094720Z-official.json`, `…T101729Z…`, `…T104820Z…` |
| G2 | all AI pods down (demo 3) | drawing goes on, timers pause, no points lost | **pass ×3.** Every running room (9) paused **5.1 s** after the scale-down (5.2 s after the last heartbeat); while the AI was down (~35 s): 1920–2116 strokes drawn, 0 snapshots queued, **0 rounds ended or started**; AI back: first guess **1.3 s** after the scale-up, workers Ready 2.5 s, no room paused at 2.6 s (the script checks the rooms only once the pods are Ready, so 2.6 s is an upper bound: the rooms had resumed by the first guess); **0 lost strokes** (drill, 3232–3296 confirmed), 0 player disconnects. Medians of 3 official runs on the measurement machine (2026-12-11, commit and images 24dead3), 15/15 checks each. (B's pre-runs on another host, before D7's change: paused 10.1 s after the scale-down) | `results/demos/demo-3/20261211T093141Z-official.json`, `…T100235Z…`, `…T103348Z…` |
| G3 | rounds interrupted during rolling update | 0 | **0** in each of 3 runs (Redis `stats:rounds_interrupted` 0 → 0, Prometheus increase 0): `helm upgrade` to a new tag of every image while 3–4 drill rooms were drawing; every Deployment rolled in 7.8 s (7.4 / 9.3 / 7.8 s), never a ready pod short (`maxUnavailable: 0`); all 30 probe players reconnected ≤ 512 ms; **0 lost strokes**. Demo 4; Medians of 3 official runs on the measurement machine (2026-12-11, commit and images 24dead3), 16/16 checks each | `results/demos/demo-4/20261211T092613Z-official.json`, `…T095718Z…`, `…T102658Z…` |
| G3 | min available pods during drain | ≥ PDB | **pass ×3.** `kubectl drain` of an agent node took **7.1 s** (7.1 / 7.1 / 7.2 s); ready pods never below the PDB: game-server min **2** (PDB 2), frontend 1 (1), ai-inference 1 (1); the 10 players on the drained node reconnected ≤ 476 ms. Demo 7; Medians of 3 official runs on the measurement machine (2026-12-11, commit and images 24dead3), 8/8 checks each | `results/demos/demo-7/20261211T094544Z-official.json`, `…T101555Z…`, `…T104645Z…` |
| G4 | game-server replicas at 200 players | > 3 (the HPA minimum, ADR-009) | **8** (the HPA maximum) in all 3 runs; first scale-out 51 s after the start (56 / 36 / 51 s); back to the minimum 3 after **95.0 s** (111.6 / 95.0 / 92.2 s; 60 s window, D3). k6: 200 players, 0 failed connects, 0 HTTP 429. Demo 5; Medians of 3 official runs on the measurement machine (2026-12-11, commit and images 24dead3), 6/6 checks each | `results/demos/demo-5/20261211T094919Z-official.json`, `…T101924Z…`, `…T105015Z…` |
| G4 | stroke fan-out p99 at 200 players | < 150 ms | **72.0 ms** server side (79.6 / 72.0 / 48.5 ms); client round trip p99 84.7 ms; 616 strokes/s. k6 ran on the same host (~53 % of one CPU, R4). 25–31 `not_drawing` errors per run: k6 players drawing between rounds, harmless. Demo 5; Medians of 3 official runs on the measurement machine (2026-12-11, commit and images 24dead3), 6/6 checks each | `results/demos/demo-5/20261211T094919Z-official.json`, `…T101924Z…`, `…T105015Z…` |
| G4 | AI cold start from 0 | measure | **On room creation** (canvases trigger, the real path): AI pod Ready **4.1 s** after the first canvas (created 2.2 s, container started 3.1 s), timers resumed **4.9 s** (checked once the pod is Ready: an upper bound), first guess **9.3 s**. **On one queued snapshot** (lag trigger): pod Ready 5.1 s, drained **6.2 s** (checked once the pod is Ready: an upper bound). Back to 0 after the players left: 117.6 s. Medians of 3 official runs on the measurement machine (2026-12-11, commit and images 24dead3) (`idle` profile, image on every node), 8/8 checks each. Pod times have 1 s resolution. (B's pre-runs on another host: Ready 3.1 s, first guess 8.1 s) | `results/demos/demo-6/20261211T093959Z-official.json`, `…T101036Z…`, `…T104132Z…` |
| G5 | alert latency | < 60 s | **AIUnavailable: 40.3 s** from the scale-down to firing and in Alertmanager (44.5 / 40.3 / 39.1 s); the workers' last heartbeat came with the command (no `preStop` sleep since 2026-12-11; D7 worst case 50 s); circuit open in Prometheus 5.5 s, pending 9.8 s; resolved 9.5 s after the AI was back. Demo 9; Medians of 3 official runs on the measurement machine (2026-12-11, commit and images 24dead3), 19/19 checks each. (B's pre-runs on another host with the 55 s budget: 52.9–55.9 s) | `results/demos/demo-9/20261211T093550Z-official.json`, `…T100633Z…`, `…T103737Z…` |
