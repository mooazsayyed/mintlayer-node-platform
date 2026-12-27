#!/usr/bin/env bash
# Run daily-scan.sh against a fake docker and a fake gh, and check what it does.
set -euo pipefail
cd "$(dirname "$0")/.."
tmp="$(mktemp -d)"; trap 'rm -rf "$tmp"' EXIT
export LOG="$tmp/log" OPEN="$tmp/open" BODY="$tmp/body" MODE="$tmp/mode"
export PATH="$tmp:$PATH"

# Only json-exporter ever has CVEs. "broken" makes the scan itself fail.
cat > "$tmp/docker" <<'EOF'
#!/usr/bin/env bash
mode=$(cat "$MODE"); image="${!#}"
[[ $mode != broken ]] || exit 1
if [[ $mode == clean || $image != *json-exporter* ]]; then echo '{"ArtifactName":"x"}'; exit; fi
echo '{"ArtifactName":"x","Results":[{"Target":"bin/x","Vulnerabilities":[
 {"Severity":"HIGH","VulnerabilityID":"CVE-2026-1","PkgName":"stdlib","InstalledVersion":"1","FixedVersion":"2"},
 {"Severity":"HIGH","VulnerabilityID":"CVE-2026-2","PkgName":"stdlib","InstalledVersion":"1","FixedVersion":"2"}]}]}'
EOF
cat > "$tmp/gh" <<'EOF'
#!/usr/bin/env bash
case "$1 $2" in
  "issue list") cat "$OPEN" ;;
  "issue view") cat "$BODY" ;;
  "label create") ;;
  *) echo "$*" | head -1 >> "$LOG" ;;
esac
EOF
chmod +x "$tmp/docker" "$tmp/gh"

title="CVEs with a fix in $(./scripts/images.sh | grep json-exporter | cut -d@ -f1)"
run() { # name, mode, open issues, issue body, expected actions
  echo "$2" > "$MODE"; printf '%b' "$3" > "$OPEN"; echo "$4" > "$BODY"; : > "$LOG"
  rc=0; ./scripts/daily-scan.sh > "$tmp/out" 2>&1 || rc=$?
  got="$(awk '{ print $1, $2, ($2 == "create" ? "" : $3) }' "$LOG" | sed 's/ *$//' | paste -sd ,)"
  [[ $2 == broken ]] && got+="exit $rc"
  if [[ "$got" == "$5" ]]; then echo "ok: $1"; else echo "FAILED: $1: expected '$5', got '$got'"; cat "$tmp/out"; exit 1; fi
}

run "new CVEs open an issue"            cves   ""             ""                      "issue create"
run "known CVEs do nothing"             cves   "7\t$title\n"  "CVE-2026-1 CVE-2026-2" ""
run "an extra CVE is added"             cves   "7\t$title\n"  "CVE-2026-1"            "issue edit 7,issue comment 7"
run "a clean image closes its issue"    clean  "7\t$title\n"  "CVE-2026-1"            "issue close 7"
run "an unused image closes its issue"  clean  "8\tCVEs with a fix in old/image:1\n" "" "issue close 8"
run "other issues are left alone"       clean  "9\tSomething else\n" ""               ""
run "a failed scan closes nothing"      broken "7\t$title\n"  "CVE-2026-1"            "exit 1"
