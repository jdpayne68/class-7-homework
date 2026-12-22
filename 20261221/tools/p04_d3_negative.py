"""D3 negative tests on a saved offline report: tamper one event, drop the OPA denial, cross-incident swap."""
import json, sys, os
sys.path.insert(0, os.getcwd())
from uuid import UUID, uuid4
from evidence.contracts import Manifest
from evidence.pipeline import verify
from adversarial.acceptance import assess
rep = json.load(open(sys.argv[1])); col = rep['evidence']; m = col['manifests'][0]
inc, cor = UUID(m['incident_id']), UUID(m['correlation_id'])
def mv(d): return verify(Manifest.model_validate_json(json.dumps(d)))
print(f"   untouched manifest verify={mv(m)}  events={m['event_count']}  sources={len(m['sources'])}")
t = json.loads(json.dumps(m)); t['records'][1]['event']['outcome'] = 'allow'
print(f"   N1 OPA deny->allow inside manifest: verify={mv(t)}  (expect False)")
d = json.loads(json.dumps(col)); mm = d['manifests'][0]
mm['records'] = [r for r in mm['records'] if r['event']['source'] != 'opa']; mm['event_count'] = len(mm['records'])
try:
    Manifest.model_validate_json(json.dumps(mm)); a = assess(d, inc, cor, signatures_reverified=True)
    print(f"   N2 OPA denial removed: checker={a.status}  reasons include {[r for r in a.reasons if 'OPA' in r or 'source' in r or 'integrity' in r][:3]}")
except Exception as e:
    print(f"   N2 OPA denial removed: rejected ({type(e).__name__})")
try:
    assess(col, uuid4(), cor); print("   N3 wrong incident ID: accepted (BAD)")
except ValueError as e:
    print(f"   N3 wrong incident ID: rejected ({e})")
a = assess(col, inc, cor)
print(f"   N4 offline fixture report through live checker: {a.status}  ({len(a.reasons)} reasons, e.g. {a.reasons[0][:60]}...)")
