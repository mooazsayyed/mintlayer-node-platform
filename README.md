# Mintlayer node on Kubernetes

Helm charts that run [Mintlayer's](https://github.com/mintlayer/mintlayer-core) published images on Kubernetes: the node, and the scanner, database and API that read from it.

**Status: early work.** One node and two copies of the API: "blue" (1.4.5) and "green" (1.5.2). Argo CD switches users between them. TLS is still being designed.

## What the node chart does

- Runs the node as a normal user (uid 10001) with a read-only root filesystem
- Keeps chain data on a persistent volume
- Lets only labelled pods reach the node's RPC port
- Pins the node image by digest

## Run it

```bash
helm install ml deploy/helm/mintlayer-node
```

No cluster yet? On an empty Ubuntu VM, this installs Kubernetes (RKE2) and the node in one go:

```bash
sudo ./scripts/install.sh testnet
```

Both start a testnet node. Settings are in [values.yaml](deploy/helm/mintlayer-node/values.yaml).

### The API

With a mainnet node running, this adds the scanner, Postgres and API at version 1.4.5:

```bash
helm install blue deploy/helm/mintlayer-api -n mintlayer
```

The next version runs beside it:

```bash
helm install green deploy/helm/mintlayer-api -n mintlayer -f deploy/helm/mintlayer-api/green.yaml
sudo ./scripts/compare.sh   # is green caught up, and does it match blue?
```

Each release has its own database, because a scanner deletes and rebuilds any database written by a different storage version. Scanner and API settings are in [values.yaml](deploy/helm/mintlayer-api/values.yaml).

### Switch users to the new version

```bash
sudo ./scripts/argocd.sh
```

After this, one line in [deploy/live/api.yaml](deploy/live/api.yaml) decides who is live:

1. `scripts/compare.sh` says `READY`
2. Change `blue` to `green` in a pull request and merge it
3. Argo CD applies it
4. If something is wrong, `git revert` sends users back to blue

### Monitoring

```bash
sudo ./scripts/monitoring.sh
```

This installs Prometheus, Grafana and five alerts: node down, node stuck, API down, API behind the node, and a mainnet rule change less than 30 days away. The node and API have no metrics of their own, so [json_exporter](https://github.com/prometheus-community/json_exporter) reads them.

---

Built by [Mooaz Sayyed](https://mooazsayyed.com). Personal project, not affiliated with Mintlayer.
