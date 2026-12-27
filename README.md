# Upgrading Mintlayer's API without downtime

Some [Mintlayer](https://github.com/mintlayer/mintlayer-core) releases change the format of the database behind the API. When the new version starts, it deletes the old tables and reads the whole chain again. Until that finishes, the API has missing data. Going back to the old version deletes them again.

It happened in 1.3.0, 1.4.1, 1.4.4 and 1.5.0. Mintlayer's changelog suggests filling a separate database first and then moving the traffic. This project does that on Kubernetes, with a check before the switch and a way back.

## How it works

```mermaid
flowchart LR
    chain([Mintlayer network]) --> node[Node 1.5.2]
    node --> blue["<b>Blue</b> 1.4.5<br/>scanner, database, API"]
    node --> green["<b>Green</b> 1.5.2<br/>scanner, database, API"]
    blue ==> live{{One line in Git}}
    green -.-> live
    live ==> users([Users])
```

1. Users stay on blue while green fills its own database.
2. [compare.sh](scripts/compare.sh) checks that green has caught up and holds the same blocks and transactions as blue. It samples 20 blocks and answers `READY` or `NOT READY`.
3. Changing `blue` to `green` in [deploy/live/api.yaml](deploy/live/api.yaml) moves the users. Argo CD applies it.
4. If something is wrong, `git revert` moves them back. Blue is still running.

## What I tested

Every pull request that changes the setup runs this on a clean VM with a real mainnet node:

| Test | Result |
|---|---|
| Switch to green and back while a client keeps sending requests | 97 of 97 requests succeeded |
| Someone changes the live version by hand | Argo CD puts it back |
| Two blocks swapped in green's database | `compare.sh` reports a mismatch |
| An unknown pod connects to the database | Blocked |
| The node stops | Monitoring notices |

The CI node only has the first few thousand blocks. A full mainnet sync is running on my own VM, and I will add how long green takes to fill and the result of the real switch.

## Security

- Pull requests are blocked if they contain a secret or a serious Kubernetes mistake.
- The containers in these charts run as a normal user with a read-only filesystem, and their images are pinned by digest.
- Only the scanner and API can reach their database. Only labelled pods can reach the node.
- On 27 December 2026, Trivy found 29 High CVEs with a fix in each of the two 1.4.5 images and none in the 1.5.2 images, so moving to green is also the security update.
- A scan runs every morning. It opens an issue when an image has a High or Critical CVE with a fix, and closes it once the image is clean or no longer used.

## Run it

On an empty Ubuntu 24.04 VM, as root. I use 8 CPUs, 32 GB of memory and a 500 GB disk.

```bash
git clone https://github.com/mooazsayyed/mintlayer-node-platform.git && cd mintlayer-node-platform

./scripts/install.sh mainnet      # Kubernetes (RKE2) and the node
export KUBECONFIG=/etc/rancher/rke2/rke2.yaml

helm install blue  deploy/helm/mintlayer-api -n mintlayer
helm install green deploy/helm/mintlayer-api -n mintlayer -f deploy/helm/mintlayer-api/green.yaml

./scripts/argocd.sh               # controls which one is live
./scripts/monitoring.sh           # Prometheus, Grafana and five alerts
./scripts/compare.sh              # is it safe to switch?
```

Argo CD follows this repository. To switch on your own cluster, fork it and change `repoURL` in [argocd/live.yaml](argocd/live.yaml).

Keep every port except SSH closed to the internet.

## Not done yet

- HTTPS
- The node, blue and green are installed with Helm by hand. Argo CD only controls the switch.
- Alerts show in Alertmanager but are not sent anywhere.
- Everything runs on one VM, so losing it means syncing again.

---

Built by [Mooaz Sayyed](https://mooazsayyed.com). Personal project, not affiliated with Mintlayer.
