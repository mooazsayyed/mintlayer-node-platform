#!/usr/bin/env bash
# Scan every image we pin and keep one GitHub issue per image with High or
# Critical CVEs that have a fix. Opens it, adds new CVEs, and closes it once the
# image is clean or no longer used. DRY_RUN=1 only prints what it would do.
# Tested by tests/daily_scan_test.sh.
set -euo pipefail
cd "$(dirname "$0")/.."

TRIVY="ghcr.io/aquasecurity/trivy:0.77.0@sha256:6c905f47039ccead7e05e9c452b9a880e02d5a410d7eb6b70fa71fd9f7f54a36"
PREFIX="CVEs with a fix in "

change() { if [[ -n "${DRY_RUN:-}" ]]; then echo "would run: gh ${*:1:3}"; else gh "$@"; fi; }
ids() { grep -oE '(CVE|GHSA)-[A-Za-z0-9-]+' | sort -u || true; }

images="$(./scripts/images.sh)"
[[ -n "$images" ]] || { echo "ERROR: no images found" >&2; exit 1; }
open="$(gh issue list --label cve --state open --limit 200 --json number,title --jq '.[] | "\(.number)\t\(.title)"')"
[[ -n "${DRY_RUN:-}" ]] || gh label create cve --color B60205 --description "Known vulnerability with a fix" --force

seen=""
for image in $images; do
  name="${image%@*}"
  title="$PREFIX${name#docker.io/}"
  seen+="$title"$'\n'
  number="$(awk -F'\t' -v t="$title" '$2 == t { print $1; exit }' <<< "$open")"

  # A failed scan must stop here. It must never look like a clean image.
  report="$(docker run --rm -v "${CACHE:-/tmp/trivy}:/root/.cache" "$TRIVY" image --quiet --format json \
    --scanners vuln --severity HIGH,CRITICAL --ignore-unfixed "$image")"
  jq -e .ArtifactName > /dev/null <<< "$report"
  rows="$(jq -r '[.Results[]? | .Target as $file | .Vulnerabilities[]?
    | "| \(.Severity) | \(.VulnerabilityID) | \(.PkgName) \(.InstalledVersion) | \(.FixedVersion) | \($file | split(" ")[0] | split("@")[0]) |"] | unique[]' <<< "$report")"
  found="$(ids <<< "$rows")"
  echo "$name: $(grep -c . <<< "$found" || true) different CVEs"

  if [[ -z "$rows" ]]; then
    [[ -z "$number" ]] || change issue close "$number" --comment "Fixed: today's scan finds nothing left in this image."
    continue
  fi

  body="$(printf '%s\n' "\`$image\`" "" \
    "To fix: use a newer image. If there is none, write down here why we can wait and until when." \
    "The daily scan closes this issue when the image is clean or no longer used." "" \
    "| Severity | CVE | Package | Fixed in | Where |" "|---|---|---|---|---|" "$rows")"
  if [[ -z "$number" ]]; then
    change issue create --title "$title" --label cve --body "$body"
  else
    old="$(gh issue view "$number" --json body --jq .body | ids)"
    [[ "$old" != "$found" ]] || continue
    change issue edit "$number" --body "$body"
    new="$(comm -13 <(echo "$old") <(echo "$found") | paste -sd ' ')"
    [[ -z "$new" ]] || change issue comment "$number" --body "New today: $new"
  fi
done

# Images we stopped using.
while IFS=$'\t' read -r number title; do
  [[ "$title" == "$PREFIX"* ]] || continue
  grep -qxF "$title" <<< "$seen" || change issue close "$number" --comment "We no longer use this image."
done <<< "$open"
