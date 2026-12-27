#!/usr/bin/env bash
# List every image pinned in this repository, one per line: name:tag@digest
set -euo pipefail
cd "$(dirname "$0")/.."
{
  awk '$1 == "repository:" { r = $2 } $1 == "tag:" { gsub(/"/, "", $2); t = $2 } $1 == "digest:" { print r ":" t "@" $2 }' deploy/helm/*/*.yaml
  awk '$1 == "image:" { print $2 }' deploy/monitoring/exporter.yaml
} | sort -u
