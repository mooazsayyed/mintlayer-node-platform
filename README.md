# Mintlayer node on Kubernetes

Helm charts that run [Mintlayer's](https://github.com/mintlayer/mintlayer-core) published images on Kubernetes: the node, and the scanner, database and API that read from it.

**Status: early work.** One node and one copy of the API ("blue"). The second copy for safe upgrades, GitOps deployment and monitoring are still being designed.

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

Each release has its own database, because a scanner deletes and rebuilds any database written by a different storage version. Scanner and API settings are in [values.yaml](deploy/helm/mintlayer-api/values.yaml).

---

Built by [Mooaz Sayyed](https://mooazsayyed.com). Personal project, not affiliated with Mintlayer.
