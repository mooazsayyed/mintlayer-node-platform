#!/usr/bin/env bash
# Install cert-manager, which gets and renews HTTPS certificates.
# Run on the VM as root, then ./scripts/monitoring.sh. Safe to run again: ./scripts/https.sh
set -euo pipefail

VERSION="v1.22.0"
SHA256="32282a777ad6a5719960dc9792877520bfa209dd5344e27f642860f28bd19301"
export KUBECONFIG="${KUBECONFIG:-/etc/rancher/rke2/rke2.yaml}"
export PATH="$PATH:/var/lib/rancher/rke2/bin:/usr/local/bin"
cd "$(dirname "$0")/.."

dir="$(mktemp -d)"
trap 'rm -rf "$dir"' EXIT
helm pull oci://quay.io/jetstack/charts/cert-manager --version "$VERSION" --destination "$dir"
chart="$dir/cert-manager-$VERSION.tgz"
echo "$SHA256  $chart" | sha256sum -c -

helm upgrade --install cert-manager "$chart" --namespace cert-manager --create-namespace \
  --set crds.enabled=true --wait --timeout 5m
kubectl apply -f deploy/https/issuer.yaml

cat <<'MSG'

Done. Next:
  1. DNS: an A record for grafana.mooazsayyed.com pointing to the VM's public IP.
  2. Firewall: open 80 and 443. Keep 6443, 9100, 9345 and 10250 closed.
  3. ./scripts/monitoring.sh, then wait a minute for the certificate:
       kubectl -n monitoring get certificate
MSG
