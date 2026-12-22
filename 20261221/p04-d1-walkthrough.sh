#!/usr/bin/env bash
# Project 04 Gate D1 walkthrough: build, verify, tamper, adversarial input, regeneration limit. Offline only.
# Run from project04_gate_d1 with .venv active.
set -uo pipefail
OUT=evidence_output; mkdir -p "$OUT"
py() { python "$@"; }
step() { echo; echo "== $*"; }

step "1 build manifest from 6-source synthetic trace"
py -m evidence.cli build --input fixtures/synthetic_trace.jsonl --output $OUT/d1-manifest.json

step "2 verify untouched manifest (expect INTEGRITY OK, exit 0)"
py -m evidence.cli verify --manifest $OUT/d1-manifest.json; echo "   exit=$?"

step "3 timeline (one correlation ID across JWT -> OPA -> MCP -> CrewAI -> LangGraph -> AWS)"
py - <<'EOF'
import json; m=json.load(open('evidence_output/d1-manifest.json'))
print(f"   incident={m['incident_id']}\n   correlation={m['correlation_id']}")
for r in m['records']:
    e=r['event']; print(f"   {r['sequence']} {e['observed_at'][11:19]} {e['source']:<9} {e['event_type']:<18} {e['outcome']:<5} {e['resource_ref']:<26} {r['record_sha256'][:12]}")
EOF

step "4 tamper: flip OPA deny -> allow after hashing (expect INTEGRITY FAILURE, exit 2)"
py - <<'EOF'
import json; m=json.load(open('evidence_output/d1-manifest.json'))
m['records'][1]['event']['outcome']='allow'; json.dump(m,open('evidence_output/d1-tampered-outcome.json','w'))
EOF
py -m evidence.cli verify --manifest $OUT/d1-tampered-outcome.json; echo "   exit=$?"

step "5 tamper: delete the AWS record and fix event_count (expect INTEGRITY FAILURE)"
py - <<'EOF'
import json; m=json.load(open('evidence_output/d1-manifest.json'))
m['records'].pop(); m['event_count']=5; json.dump(m,open('evidence_output/d1-tampered-drop.json','w'))
EOF
py -m evidence.cli verify --manifest $OUT/d1-tampered-drop.json; echo "   exit=$?"

step "6 adversarial input: a line claims source_verified=true (expect build refused)"
sed '1s/"source_verified":false/"source_verified":true/' fixtures/synthetic_trace.jsonl > $OUT/adv-verified.jsonl
py -m evidence.cli build --input $OUT/adv-verified.jsonl --output $OUT/should-not-exist.json 2>&1 | tail -1
[[ -e $OUT/should-not-exist.json ]] && echo "   FAIL: manifest written" || echo "   PASS: refused, no manifest written"

step "7 adversarial input: unknown field smuggled into a record (expect build refused)"
sed '2s/"source_verified":false/"source_verified":false,"admin_override":true/' fixtures/synthetic_trace.jsonl > $OUT/adv-field.jsonl
py -m evidence.cli build --input $OUT/adv-field.jsonl --output $OUT/should-not-exist.json 2>&1 | tail -1

step "8 LIMITATION: holder rewrites OPA deny->allow and REGENERATES the whole chain"
sed '2s/"outcome":"deny"/"outcome":"allow"/; 2s/Outside assigned account permissions/Within assigned account permissions/' fixtures/synthetic_trace.jsonl > $OUT/forged.jsonl
py -m evidence.cli build --input $OUT/forged.jsonl --output $OUT/d1-forged.json | head -1
py -m evidence.cli verify --manifest $OUT/d1-forged.json
py - <<'EOF'
import json
a=json.load(open('evidence_output/d1-manifest.json'))['final_sha256']; b=json.load(open('evidence_output/d1-forged.json'))['final_sha256']
print(f"   original final={a[:16]}  forged final={b[:16]}  -> only a digest anchored OUTSIDE the holder's control (e.g. S3 Object Lock) exposes this")
EOF

step "9 tests"
py -m pytest -q 2>&1 | tail -1
