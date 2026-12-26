# Mintlayer node on Kubernetes

A Helm chart that runs [Mintlayer's](https://github.com/mintlayer/mintlayer-core) published node image on Kubernetes.

**Status: early work.** The chart runs a single node. The indexer, API, GitOps deployment and monitoring are still being designed.

## What the chart does

- Runs the node as a normal user (uid 10001) with a read-only root filesystem
- Keeps chain data on a persistent volume
- Lets only labelled pods reach the node's RPC port
- Pins the node image by digest

## Run it

```bash
helm install ml deploy/helm/mintlayer-node
```

This starts a testnet node. Settings are in [values.yaml](deploy/helm/mintlayer-node/values.yaml).

---

Built by [Mooaz Sayyed](https://mooazsayyed.com). Personal project, not affiliated with Mintlayer.
