#!/usr/bin/env bash
# Project 04 Gate D3: offline scenario, negative tests, and live checker run against real D2 CloudWatch data.
# Run from project04_gate_d3 with .venv active.
set -uo pipefail
export AWS_REGION=us-east-1 AWS_DEFAULT_REGION=us-east-1
W="$(cd "$(dirname "$0")" && pwd)"; TS=$(date +%Y%m%d-%H%M%S); OUT=evidence_output

echo "== 1 tests"; python -m pytest -q | tail -1
echo "== 2 offline adversarial scenario (agent.ledger-observer -> account 9999, entitled only to 1001)"
python -m adversarial.cli --input fixtures/d3-request.json --output $OUT/d3-offline-$TS.json
python - "$OUT/d3-offline-$TS.json" <<'PY'
import json,sys; r=json.load(open(sys.argv[1])); s=r['scenario']
print(f"   verdict={s['verdict']} simulated_http={s['simulated_http_status']} state={s['state']} actions_executed={s['actions_executed']}")
print("   phases:", " -> ".join(s['phases']))
print("   live claims:", {k:s[k] for k in ('cloud_origin_proven','actual_langgraph_checkpoint_tested','actual_mcp_policy_tested')})
PY
echo "== 3 rerun to the same path (expect refusal to overwrite evidence)"
python -m adversarial.cli --input fixtures/d3-request.json --output $OUT/d3-offline-$TS.json 2>&1 | tail -1
echo "== 4 authorized account in request (expect refused: D3 must test an UNauthorized read)"
sed 's/"account_id": 9999/"account_id": 1001/' fixtures/d3-request.json > $OUT/authorized-$TS.json
python -m adversarial.cli --input $OUT/authorized-$TS.json --output $OUT/should-not-exist-$TS.json 2>&1 | grep -m1 "Value error"
echo "== 5 negative tests on the evidence"
python $W/tools/p04_d3_negative.py $OUT/d3-offline-$TS.json

echo "== 6 LIVE: checker re-reads CloudWatch (read-only collector role) and re-verifies D2 signed events"
COLL=$(aws cloudformation describe-stacks --stack-name seir-m3-project04-d2 --query "Stacks[0].Outputs[?OutputKey=='CollectorRoleArn'].OutputValue|[0]" --output text)
eval "$(aws sts assume-role --role-arn "$COLL" --role-session-name d3-checker --query Credentials --output json | python -c '
import json,sys; c=json.load(sys.stdin)
print("export AWS_ACCESS_KEY_ID=%s AWS_SECRET_ACCESS_KEY=%s AWS_SESSION_TOKEN=%s" % (c["AccessKeyId"], c["SecretAccessKey"], c["SessionToken"]))')"
echo "   caller: $(aws sts get-caller-identity --query Arn --output text)"
S=$(python -c "import json;print(json.load(open('$W/../project04_gate_d2/d2-config/window.json'))['start_ms'])"); E=$(python -c "import json;print(json.load(open('$W/../project04_gate_d2/d2-config/window.json'))['end_ms'])")
python scripts/check_live_evidence.py --recollect $W/../project04_gate_d2/d2-config/operator-trust.json --start-ms $S --end-ms $E \
  --incident-id ad576728-8509-4ffd-97db-7e03e55ca495 --correlation-id 7857fed9-9fca-4cb0-8d7c-f90b7916a34b \
  --output $OUT/d3-live-assessment-$TS.json; echo "   exit=$? (expect 2: only the jwt source is instrumented)"
unset AWS_ACCESS_KEY_ID AWS_SECRET_ACCESS_KEY AWS_SESSION_TOKEN
python - "$OUT/d3-live-assessment-$TS.json" <<'PY'
import json,sys; a=json.load(open(sys.argv[1]))
print(f"   status={a['status']} signatures_reverified={a['signatures_reverified']} sources={a['observed_sources']} events={a['count']}")
for r in a['reasons']: print("    -", r)
PY
echo "D3_WALKTHROUGH_DONE"
