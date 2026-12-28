#!/usr/bin/env bash
# Install Prometheus, Grafana and our alerts.
# Run on the VM as root, after install.sh. Safe to run again: ./scripts/monitoring.sh
set -euo pipefail

VERSION="96.11.0"
SHA256="ac896d7acdda6d1e90abef05eb2006720c225deeb0eff77ac204b1ae65b61e03"
export KUBECONFIG="${KUBECONFIG:-/etc/rancher/rke2/rke2.yaml}"
export PATH="$PATH:/var/lib/rancher/rke2/bin:/usr/local/bin"
cd "$(dirname "$0")/.."

chart="$(mktemp --suffix=.tgz)"
trap 'rm -f "$chart"' EXIT
curl -fsSL "https://github.com/prometheus-community/helm-charts/releases/download/kube-prometheus-stack-$VERSION/kube-prometheus-stack-$VERSION.tgz" -o "$chart"
echo "$SHA256  $chart" | sha256sum -c -

helm upgrade --install monitoring "$chart" --namespace monitoring --create-namespace \
  -f deploy/monitoring/helm/values.yaml --wait --timeout 10m
kubectl apply -f deploy/monitoring/
kubectl -n mintlayer rollout status deployment/json-exporter --timeout=120s

cat <<'MSG'

Done. Keep port 9100 closed in the firewall: node-exporter listens on the VM itself.
Grafana: https://grafana.mooazsayyed.com (after scripts/https.sh, DNS and ports 80 and 443)
  user admin, password:
    kubectl -n monitoring get secret monitoring-grafana -o jsonpath='{.data.admin-password}' | base64 -d; echo
Without the domain, from your laptop:
  on the VM:       kubectl -n monitoring port-forward svc/monitoring-grafana 3001:80
  on your laptop:  ssh -L 3001:localhost:3001 <user>@<vm>   then open http://localhost:3001
MSG
