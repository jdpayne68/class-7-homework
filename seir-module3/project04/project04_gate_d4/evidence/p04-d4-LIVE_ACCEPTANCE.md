# Live acceptance register (student-completed, pending instructor verification)

**Status meanings:**
- **OBSERVED:** I measured it live in AWS. This is my own observation, pending instructor review.
- **PENDING:** not done.
- **BLOCKER:** a missing precondition.

| Required proof | Status | Observation preserved |
|---|---|---|
| B3 IdP auth | OBSERVED | Entra v2 issuer `login.microsoftonline.com/<tenant>/v2.0`, audience = API app ID, JWKS from Entra. Accept/deny trace: B4 JWT-01..05 ([p04-b4-SECURITY-REPORT.md](../../project04_gate_b4/evidence/p04-b4-SECURITY-REPORT.md)) |
| OPA and MCP denial | OBSERVED | B4 OPA-01/03 deny, OK-01 allow. 11 proxy deny audit lines with reason codes; only 1 bank event (the allowed call) |
| MCP original path retired | OBSERVED | A4 McpService desired 0 / running 0 (read 2026-12-21); B3 `retire_legacy_a4.sh` + verify passed; GatewaySG ingress only from ClientSG |
| Source instrumentation | **BLOCKER** | Only a classroom jwt emitter (D2), with a key held in memory and discarded. No signing in the B3, OPA, MCP, CrewAI or LangGraph services; no rotation policy |
| AWS CloudWatch trace | OBSERVED (partial) | D2/D3: read-only CollectorRole, log group `/aws/ecs/seir-d2/jwt` and B3 gateway group, us-east-1, account 111122223333; D3 re-verified FAIL (1/6 sources) |
| Transport TLS | OBSERVED | B4 TLS-01..03, hostname-verified bank hop (gateway→bank :8765). Certificates expire 2026-12-28 |
| CrewAI findings | OBSERVED | C2 Bedrock Haiku 4.5 (and Sonnet 4.6 comparison): strict Pydantic report, 4 specialists, evidence ID evt-001, no tools |
| LangGraph ECS recovery | OBSERVED | C4 tasks `25be29e5` (start), `dfe0c61e` (inspect), `ef80e911` (resume): same thread `eb5e6a8c-…`; duplicate start and terminal resume refused; no replayed analysis |
| Human review identity | PENDING | Reviewer is the asserted label `instructor`; no authenticated principal |
| Ledger unchanged | PENDING | No before/after reconciliation taken |
| Financial privilege boundaries | OBSERVED (partial) | SG reachability: only the A4/B3 BankSGs and the Lab03 AppSG reach the ledger DB; C4 TaskSG cannot. Postgres GRANTs for the bank read role not re-inspected in D4 |
| Independent evidence anchor | OBSERVED (same-account) | SHA-256 list of all 67 evidence files (list sha256 `9d80ec108e91ea93…`) stored in S3 Object Lock **COMPLIANCE** until 2026-12-23T04:46:02Z: bucket `seir-m3-project04-d4-anchor-anchorbucket-fhrj0t54wnwl`, version `glMqhCiteLI9gSIaPLeF2eCxytL9oDVO`. S3-stored ChecksumSHA256 equals the local file. Versioned delete, retention downgrade and governance bypass were all denied; all 67 files re-verified against the anchored copy. Limit: same AWS account and only 1 day; production needs a separate account and longer retention |

## Signoff

The student does not sign as reviewer. The instructor signs only after reviewing the artifacts listed in [`p04-d4-CAPSTONE_REPORT.md`](p04-d4-CAPSTONE_REPORT.md).

The BLOCKER (service source signing) means the end-to-end provenance claim stays unproven. **No replacement logs were manufactured.**
