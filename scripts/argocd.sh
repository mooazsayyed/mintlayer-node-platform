#!/usr/bin/env bash
# Install Argo CD and let it control which colour is live.
# Run on the VM as root, after install.sh. Safe to run again: ./scripts/argocd.sh
set -euo pipefail

ARGOCD_VERSION="v3.6.7"
export KUBECONFIG="${KUBECONFIG:-/etc/rancher/rke2/rke2.yaml}"
export PATH="$PATH:/var/lib/rancher/rke2/bin"
cd "$(dirname "$0")/.."

kubectl create namespace argocd --dry-run=client -o yaml | kubectl apply -f -
# Server-side: some of Argo CD's definitions are too big for a normal apply.
kubectl apply --server-side --force-conflicts -n argocd \
  -f "https://raw.githubusercontent.com/argoproj/argo-cd/$ARGOCD_VERSION/manifests/install.yaml"
kubectl -n argocd rollout status deployment,statefulset --timeout=300s
kubectl apply -f argocd/live.yaml

echo
echo "Done. See what Argo CD is doing:  kubectl -n argocd get application live"
