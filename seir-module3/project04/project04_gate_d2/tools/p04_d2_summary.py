"""Summarize a D2 collector output file without printing any raw log body."""
import json, sys
d = json.load(open(sys.argv[1]))
c = d['claims']
print(f"   verified={c['signature_verified_count']} quarantined={len(d['quarantine'])} manifests={len(d['manifests'])} "
      f"cloud_origin_proven={c['cloud_origin_proven']} complete_log_delivery_proven={c['complete_log_delivery_proven']}")
for r in d['receipts']:
    print(f"   receipt  {r['key_id']} event={r['event_id'][:8]} transport={r['transport']} payload_sha256={r['payload_sha256'][:12]}")
reasons = {}
for q in d['quarantine']: reasons[q['reason']] = reasons.get(q['reason'], 0) + 1
if reasons: print('   quarantine reasons:', reasons)
for m in d['manifests']:
    print(f"   manifest incident={m['incident_id'][:8]} events={m['event_count']} all_sources_verified={m['all_sources_verified']} final={m['final_sha256'][:12]}")
