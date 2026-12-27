#!/usr/bin/env bash
# Is green safe to switch to? Run on the VM as root: ./scripts/compare.sh
# 1. The node and green are caught up.  2. Blue and green list the same blocks and transactions.
# Balances are not compared: 1.5.0 corrected some on purpose, so they may differ.
set -euo pipefail

MAX_LAG="${MAX_LAG:-2}"   # blocks green may be behind the node
export KUBECONFIG="${KUBECONFIG:-/etc/rancher/rke2/rke2.yaml}"
export PATH="$PATH:/var/lib/rancher/rke2/bin"

url() { kubectl -n mintlayer get svc "$1" -o jsonpath='http://{.spec.clusterIP}:{.spec.ports[0].port}'; }
get() { curl -sf --max-time 20 "$1" || { echo "ERROR: no answer from $1" >&2; return 1; }; }
tip() { get "$1/chain/tip" | grep -oE '"block_height":[0-9]+' | grep -oE '[0-9]+$'; }

blue="$(url blue-api)/api/v2"
green="$(url green-api)/api/v2"
node="$(url ml-mintlayer-node-rpc)"
pass="$(kubectl -n mintlayer get secret ml-mintlayer-node-rpc -o jsonpath='{.data.password}' | base64 -d)"

# The password goes in through stdin so it does not show in the process list.
info="$(curl -sf --max-time 20 -K - -H 'Content-Type: application/json' \
  -d '{"jsonrpc":"2.0","id":1,"method":"chainstate_info","params":{}}' "$node" <<< "user = \"mintlayer:$pass\"")"
n="$(grep -oE '"best_block_height":[0-9]+' <<< "$info" | grep -oE '[0-9]+$')"
b="$(tip "$blue")"
g="$(tip "$green")"
echo "node $n | blue $b | green $g"

ready=yes
if ! grep -q '"is_initial_block_download":false' <<< "$info"; then
  echo "WAIT: the node is still downloading the chain"; ready=no
fi
if (( n - g > MAX_LAG )); then
  echo "WAIT: green is $((n - g)) blocks behind the node"; ready=no
fi

# 20 heights spread from block 1 to the newest block both have.
top=$(( b < g ? b : g ))
(( top >= 20 )) || { echo "NOT READY: too few blocks to compare"; exit 1; }
for i in $(seq 0 19); do
  h=$(( 1 + i * (top - 1) / 19 ))
  b_id="$(get "$blue/chain/$h")"
  g_id="$(get "$green/chain/$h")"
  [[ "$b_id" == "$g_id" ]] || { echo "MISMATCH: block $h is $b_id on blue, $g_id on green"; exit 1; }
  id="$(tr -d '"' <<< "$b_id")"
  b_txs="$(get "$blue/block/$id/transaction-ids")"
  g_txs="$(get "$green/block/$id/transaction-ids")"
  [[ "$b_txs" == "$g_txs" ]] || { echo "MISMATCH: different transactions in block $h"; exit 1; }
done
echo "SAME: 20 blocks and their transactions match, up to block $top"

[[ $ready == yes ]] || { echo "NOT READY"; exit 1; }
echo "READY to switch"
