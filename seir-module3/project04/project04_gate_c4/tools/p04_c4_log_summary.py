"""Summarize one C4 task log (stdin): one line for incident JSON, otherwise the last 2 log lines."""
import json
import sys

text = sys.stdin.read()
start = text.find("{")
if start >= 0:
    try:
        d = json.loads(text[start:])
    except ValueError:
        d = None
    if isinstance(d, dict) and "incident_id" in d:
        r = d.get("report") or {}
        x = d.get("decision") or {}
        print("   incident=%s status=%s pending=%s findings=%d severity=%s decision_approved=%s reviewer=%s actions_executed=%s" % (
            d["incident_id"], d["status"], d["pending_nodes"], len(r.get("findings", [])),
            r.get("overall_severity"), x.get("approved"), x.get("reviewer"), d["actions_executed"]))
        sys.exit()
for line in text.strip().splitlines()[-2:]:
    print("   log:", line[:200])
