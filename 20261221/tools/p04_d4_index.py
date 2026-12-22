"""Build D4 external_evidence/index.json from my real gate artifacts. Reviewer is a self-review label:
it is NOT an authenticated or independent reviewer, and the D4 tool never treats it as one."""
import json, sys
from datetime import datetime, timezone
now = datetime.now(timezone.utc).replace(microsecond=0).isoformat().replace('+00:00', 'Z')
R = 'student-self-review-pending-instructor'
rows = [
 ('D4-01', 'p04-b4-SECURITY-REPORT.md', 'B4 live matrix JWT-01..05: Entra v2 access token accepted; ID token, wrong audience, expired and unsigned rejected', True),
 ('D4-01', 'p04-b3-SUBMISSION.md', 'B3 positive smoke 8/8 with Entra token; issuer, audience and JWKS configuration recorded', True),
 ('D4-02', 'p04-b4-SECURITY-REPORT.md', 'B4 OPA-01/03 deny out-of-scope account, OK-01 allow entitled account; proxy audit reason codes', True),
 ('D4-03', 'p04-b4-SECURITY-REPORT.md', 'B4 TOOL-01/02 unknown and write tools refused; PRM prompt-injection checks; A4 MCP retired 0/0', True),
 ('D4-04', 'p04-d2-live.json', 'D2 live CloudWatch collection: 2 signed events verified, 6 adversarial lines quarantined, read-only role', True),
 ('D4-04', 'p04-d2-b3-unsigned.json', 'D2 live: 53 real unsigned B3 proxy lines quarantined, none upgraded to verified', True),
 ('D4-04', 'p04-d3-live-assessment.json', 'D3 checker re-read CloudWatch and re-verified signatures: FAIL, only jwt source instrumented', True),
 ('D4-05', 'p04-c2-crewai-bedrock-report.json', 'C2 CrewAI on Bedrock Haiku 4.5: strict Pydantic report, 4 specialists, no actions, code-computed severity', True),
 ('D4-06', 'p04-c4-SUBMISSION.md', 'C4 eight distinct ECS tasks on one Postgres checkpoint thread: pause, inspect, reject, duplicate and terminal refused', True),
 ('D4-07', 'p04-b4-SECURITY-REPORT.md', 'B4 TLS-01..03 hostname-verified bank hop; NET-01..04 security group reachability', True),
 ('D4-07', 'p04-c4-SUBMISSION.md', 'C4 task SG has no path to banking RDS; checkpoint RDS private and encrypted; separate secrets', True),
]
json.dump([{'control_id': c, 'filename': f, 'description': d, 'reviewer': R, 'reviewed_at': now,
            'verified_observation': v} for c, f, d, v in rows], open(sys.argv[1], 'w'), indent=2)
print(f'   index: {len(rows)} artifact entries across {len({r[0] for r in rows})} controls; D4-08 ledger intentionally has none')
