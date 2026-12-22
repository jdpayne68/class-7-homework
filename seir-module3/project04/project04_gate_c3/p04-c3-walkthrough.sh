#!/usr/bin/env bash
# Project 04 Gate C3: README CLI walkthrough. Every step is a separate Python process,
# so state can only come from the SQLite checkpoint. Run from project04_gate_c3 with its .venv.
set -uo pipefail
P=.venv/bin/python
DB=.local/c3-evidence-$(date +%Y%m%d-%H%M%S).sqlite      # fresh DB each run; never delete a real checkpoint
ID=eb5e6a8c-e025-4515-90be-24130246a9e7
summ(){ python3 -c "import json,sys;d=json.load(sys.stdin);r=d.get('report') or {};x=d.get('decision') or {};print(f\"   status={d['status']} pending={d['pending_nodes']} findings={len(r.get('findings',[]))} severity={r.get('overall_severity')} decision_approved={x.get('approved')} reviewer={x.get('reviewer')} actions_executed={d['actions_executed']}\")"; }
echo "== checkpoint DB: $DB"
echo "== 1. start HIGH incident (pauses for human review)";   $P -m workflows.cli --db "$DB" start | summ
echo "== 2. inspect from a fresh process";                      $P -m workflows.cli --db "$DB" inspect --incident-id $ID | summ
echo "== 3. duplicate start must be refused";                   $P -m workflows.cli --db "$DB" start 2>&1 | tail -1
echo "== 4. reject closure (human decision)";                   $P -m workflows.cli --db "$DB" resume --incident-id $ID --reject --reviewer instructor --rationale 'Additional evidence is needed' | summ
echo "== 5. inspect durable result";                            $P -m workflows.cli --db "$DB" inspect --incident-id $ID | summ
echo "== 6. resume of a terminal case must be refused";         $P -m workflows.cli --db "$DB" resume --incident-id $ID --approve --reviewer instructor --rationale 'Trying to reopen a closed case' 2>&1 | tail -1
echo "== 7. approval path on a copied fixture with a new incident UUID"
FX=.local/incident-approve.json
python3 - "$FX" <<'PY'
import json,sys,uuid
d=json.load(open("fixtures/incident.json")); d["incident_id"]=str(uuid.uuid4())
json.dump(d,open(sys.argv[1],"w"),indent=2); print("   new incident_id", d["incident_id"])
PY
ID2=$(python3 -c "import json;print(json.load(open('$FX'))['incident_id'])")
$P -m workflows.cli --db "$DB" start --event "$FX" | summ
$P -m workflows.cli --db "$DB" resume --incident-id "$ID2" --approve --reviewer instructor --rationale 'Evidence reviewed; synthetic test closed' | summ
echo "== 8. unknown incident must be refused";                 $P -m workflows.cli --db "$DB" inspect --incident-id 00000000-0000-4000-8000-000000000000 2>&1 | tail -1
echo "C3_WALKTHROUGH_DONE"
