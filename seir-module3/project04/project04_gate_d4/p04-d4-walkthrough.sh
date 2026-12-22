#!/usr/bin/env bash
# Project 04 Gate D4: synthetic assessment, assessment with my real gate artifacts, tamper and anti-relabel checks.
# Run from project04_gate_d4 with .venv active. Offline; no AWS calls.
set -uo pipefail
W="$(cd "$(dirname "$0")" && pwd)"; EV=$W/evidence; TS=$(date +%Y%m%d-%H%M%S); OUT=evidence_output
echo "== 1 tests"; python -m pytest -q | tail -1
echo "== 2 synthetic-only assessment (expect SYNTHETIC_ONLY_NOT_LIVE_VERIFIED)"
python -m capstone --report $OUT/d3-offline-report.json --output $OUT/d4-synthetic-$TS.json
echo "== 3 external evidence from my live gates (copied, hashed by the tool)"
mkdir -p external_evidence
for f in p04-b3-SUBMISSION.md p04-b4-SECURITY-REPORT.md p04-c2-crewai-bedrock-report.json p04-c4-SUBMISSION.md p04-d2-live.json p04-d2-b3-unsigned.json p04-d3-live-assessment.json; do cp "$(find "$W/.." -path "*/evidence/$f" | head -1)" external_evidence/; done
python $W/tools/p04_d4_index.py external_evidence/index.json
python -m capstone --report $OUT/d3-offline-report.json --external-artifact-index external_evidence/index.json --external-root external_evidence --output $OUT/d4-with-artifacts-$TS.json
python - "$OUT/d4-with-artifacts-$TS.json" <<'PY'
import json,sys; a=json.load(open(sys.argv[1]))
print(f"   verdict={a['verdict']} chain={a['offline_chain_valid']} consistent={a['evidence_consistent']}")
for r in a['control_results']:
    print(f"   {r['control_id']} {r['control_name'][:34]:<34} {r['status']:<24} artifacts={r['external_artifacts_submitted']} compliance_assertion={r['compliance_assertion']}")
PY
echo "== 4 recorded artifact hashes vs files on disk, then tamper one"
python - "$OUT/d4-with-artifacts-$TS.json" <<'PY'
import json,sys,hashlib
a=json.load(open(sys.argv[1])); seen={}
for x in a['live_artifacts']: seen[x['filename']]=x['sha256']
ok=sum(hashlib.sha256(open('external_evidence/'+f,'rb').read()).hexdigest()==h for f,h in seen.items())
print(f"   {ok}/{len(seen)} files match their recorded SHA-256")
open('external_evidence/p04-c4-SUBMISSION.md','a').write('\nEdited after review.\n')
bad=[f for f,h in seen.items() if hashlib.sha256(open('external_evidence/'+f,'rb').read()).hexdigest()!=h]
print(f"   after editing one file: mismatched = {bad}")
PY
cp "$W/../project04_gate_c4/evidence/p04-c4-SUBMISSION.md" external_evidence/
echo "== 5 path traversal in index (expect refused)"
echo '[{"control_id":"D4-01","filename":"../README.md","description":"attempt to escape evidence dir","reviewer":"x-y-z","reviewed_at":"2026-12-21T00:00:00Z"}]' > $OUT/bad-index-$TS.json
python -m capstone --report $OUT/d3-offline-report.json --external-artifact-index $OUT/bad-index-$TS.json --external-root external_evidence --output $OUT/nope-$TS.json 2>&1 | tail -1
echo "== 6 D3 report relabelled as live (expect refused)"
python -c "import json;r=json.load(open('$OUT/d3-offline-report.json'));r['scenario']['mode']='live_verified_by_aws';json.dump(r,open('$OUT/relabel-$TS.json','w'))"
python -m capstone --report $OUT/relabel-$TS.json --output $OUT/nope2-$TS.json 2>&1 | tail -1
echo "D4_WALKTHROUGH_DONE"
