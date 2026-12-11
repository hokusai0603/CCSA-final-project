# Fresh-cluster bring-up

`20261211-fresh-cluster.tsv`: three times on the measurement machine (commit 70275e8), each from `make cluster-down`: `make cluster-up EXPOSE=1`, `monitoring`, `keda`, `build`, then `make demo-1` (official, on the new cluster: its result files are `results/demos/demo-1/20261211T1201*`, `…T1204*`, `…T1209*`), and `make preload` after the last one. Seconds per step, wall clock.

- `build` used the Docker build cache (the images had been built before): it mostly tags and imports the four app images into the nodes. A build without cache takes longer.
- `demo-1` is the whole demo script (checks and players included); its `deploy_seconds` (the `make deploy` itself) is in its result file.
- The cluster was created with `EXPOSE=1` (ingress on 0.0.0.0) because it was kept for a live demo afterwards.
