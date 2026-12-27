#!/usr/bin/env bash
# One-shot setup of a single Ubuntu VM: RKE2, storage, Helm and a Mintlayer node.
# Safe to run again. Usage: sudo ./scripts/install.sh [testnet|mainnet]
set -euo pipefail

NETWORK="${1:-testnet}"
RKE2_VERSION="v1.37.4+rke2r1"
LOCAL_PATH_VERSION="v0.0.39"
HELM_VERSION="v4.3.3"
HELM_SHA256="6cdf79e68da335e67f615c89c9ff090ff4733dbfef5ee8fd5f93ffbdd7460656"

die() { echo "ERROR: $*" >&2; exit 1; }
step() { echo; echo "==> $*"; }

[[ "$NETWORK" == testnet || "$NETWORK" == mainnet ]] || die "network must be testnet or mainnet"
[[ $EUID -eq 0 ]] || die "run with sudo"
[[ "$(uname -m)" == x86_64 ]] || die "only x86_64 is supported"
# Do not install over another Kubernetes that already owns the API port.
if ! systemctl is-active --quiet rke2-server && ss -Hltn 'sport = :6443' | grep -q .; then
  die "port 6443 is already in use"
fi

chart="$(cd "$(dirname "$0")/.." && pwd)/deploy/helm/mintlayer-node"
tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT

step "RKE2 $RKE2_VERSION"
# The installer comes from the release tag, so it cannot change under us.
curl -fsSL "https://raw.githubusercontent.com/rancher/rke2/${RKE2_VERSION/+/%2B}/install.sh" -o "$tmp/rke2.sh"
INSTALL_RKE2_VERSION="$RKE2_VERSION" sh "$tmp/rke2.sh"
systemctl enable --now rke2-server
export KUBECONFIG=/etc/rancher/rke2/rke2.yaml
export PATH="$PATH:/var/lib/rancher/rke2/bin:/usr/local/bin"
kubectl wait --for=condition=Ready node --all --timeout=300s

step "Storage: local-path $LOCAL_PATH_VERSION"
# RKE2 ships without a storage class.
# shortcut: data lives on this VM's disk, move to Longhorn when there is a second VM.
kubectl apply -f "https://raw.githubusercontent.com/rancher/local-path-provisioner/$LOCAL_PATH_VERSION/deploy/local-path-storage.yaml"
kubectl annotate storageclass local-path storageclass.kubernetes.io/is-default-class=true --overwrite
kubectl -n local-path-storage rollout status deployment/local-path-provisioner --timeout=180s

step "Helm $HELM_VERSION"
curl -fsSL "https://get.helm.sh/helm-$HELM_VERSION-linux-amd64.tar.gz" -o "$tmp/helm.tgz"
echo "$HELM_SHA256  $tmp/helm.tgz" | sha256sum -c -
tar -xzf "$tmp/helm.tgz" -C "$tmp"
install -m 0755 "$tmp/linux-amd64/helm" /usr/local/bin/helm

step "Mintlayer node ($NETWORK)"
helm upgrade --install ml "$chart" --namespace mintlayer --create-namespace \
  --set network="$NETWORK" --wait --timeout 10m
kubectl -n mintlayer get pods,pvc

cat <<MSG

Done. The node now downloads the chain, which takes a while.
  sudo KUBECONFIG=$KUBECONFIG /var/lib/rancher/rke2/bin/kubectl -n mintlayer logs -f ml-mintlayer-node-0
  sudo du -sh /opt/local-path-provisioner     # disk used by the chain

Firewall: only SSH and the node's P2P port need to be public.
Keep 6443, 9345, 10250 and 8472/udp closed to the internet.
MSG
