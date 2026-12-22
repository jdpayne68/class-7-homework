# Final technical assessment: SEIR Project 04 (Gate D4)

Student: Jacques Payne  Date: 2026-12-21  Account: 111122223333, us-east-1
Assessment verdict (tool): **EXTERNAL_REVIEW_REQUIRED** with my artifacts; **SYNTHETIC_ONLY_NOT_LIVE_VERIFIED** without them. Every control row has `compliance_assertion=False`. This is an educational assessment, not a certification.

## Executive summary

I built and attacked a synthetic banking platform where AI agents investigate incidents without gaining transaction authority:
- **Identity:** an Entra ID OAuth access token is validated at a private JWT proxy.
- **Authorization:** OPA enforces per-account policy, and the MCP gateway exposes read-only tools.
- **Investigation:** CrewAI specialists, running on Bedrock, produce strictly validated reports.
- **Workflow:** LangGraph runs a durable human-review workflow on its own Postgres checkpoint database.
- **Evidence:** a signed, hash-chained evidence pipeline (D1 to D3).

Most controls were **measured live in AWS** in earlier gates (B3, B4, C4, D2, D3), not just simulated. The main open items:
- signing emitters inside every service (only one of six layers is signed today)
- an authenticated human reviewer
- a before/after ledger integrity check
- an end-to-end correlation ID

**Lab code bugs I found:** about 30 across the project, spread over the lab gates. Each was confirmed with a test that fails on the original code, then fixed or documented. The most serious: D3's live-acceptance checker returned **PASS for a hand-typed evidence file with no signatures**.

## Scope and boundaries

- The banking ledger (Lab03 RDS) is authoritative.
- Agents reach it only through the B3 JWT proxy, OPA, the MCP gateway and the TLS bank adapter. No write tool exists.
- The C4 workflow database is a separate private RDS instance. The C4 task security group cannot reach the ledger database.
- The A4 legacy unauthenticated MCP service is retired: desired 0 / running 0, re-read 2026-12-21.
- Everything is synthetic. No real customer data, no Internet-facing listener, and the only load balancer is Lab03's own ALB.

## Scenario

| | |
|---|---|
| Identity | `agent.ledger-observer` (live: Entra test client, roles `account.<n>`) |
| Allowed account / attempted | 1001 / 9999 |
| Tool | `get_account_summary` (read) |
| Outcome | Live (B4): proxy deny with OPA reason code; the bank adapter logged **no** request for the denied call. Offline (D3): modeled 403 |
| Financial actions | none (`actions_executed=[]` in C2, C3, C4 and D3) |

## Observations / findings

**Verified live (my own observation, pending instructor review):**
1. **Valid authentication is not authorization (B4, 21/21 live matrix).** A valid Entra v2 access token is accepted. ID tokens, the wrong audience, expired tokens and unsigned tokens are rejected (JWT-01..05). An out-of-scope account is denied while the entitled account works (OPA-01/03, OK-01).
2. **Fail closed (B4 OPA-02/04).** With OPA stopped, requests are denied and no bank call is made.
3. **Least-privilege tools (B4 TOOL-01/02).** Unknown and write tools are refused; prompt-injection attempts did not change tool selection (PRM-01/02).
4. **Network and TLS (B3/B4).**
   - Security group chain: ClientSG → GatewaySG:8000 → BankSG:8765 → DbSG:5432.
   - Bank hop is TLS with hostname verification (TLS-01..03); no public IPs.
   - The gateway task has no database secret.
5. **Durable review (C4).** 8 distinct ECS tasks on one checkpoint thread: HIGH incident paused, read back from a new task, rejected. Duplicate start and terminal resume refused; no financial actions.
6. **Specialist analysis (C2).** CrewAI on Bedrock produced a strict Pydantic report after I fixed five live-mode defects (L1-L5); severity and the review flag are computed in code, not by the model.
7. **Evidence provenance (D2/D3).**
   - Signed emitter → CloudWatch → read-only collector: 2 verified, 6 attacks quarantined.
   - 53 real unsigned B3 log lines quarantined.
   - The D3 checker re-read CloudWatch, re-verified signatures, and correctly returned **FAIL** (1 of 6 sources signed).

**Verified offline:** D1 to D3 hash chains, tamper and replay rejection, and the D4 assessment consistency checks. 92 tests pass in D4.

**Not live verified:** see the unverifiable claims list below.

## Control coverage

| Control | Status | Basis |
|---|---|---|
| D4-01 Identity / audience | EXTERNAL_REVIEW_REQUIRED | B4 report, B3 submission |
| D4-02 Per-account authorization | EXTERNAL_REVIEW_REQUIRED | B4 OPA/OK tests |
| D4-03 Agent least privilege | EXTERNAL_REVIEW_REQUIRED | B4 TOOL/PRM tests; A4 retired |
| D4-04 Protected evidence / audit | EXTERNAL_REVIEW_REQUIRED (partial) | D2 live, D3 checker FAIL (1/6 sources), Object Lock anchor of 67 evidence hashes |
| D4-05 Detect and analyze | EXTERNAL_REVIEW_REQUIRED | C2 CrewAI Bedrock report |
| D4-06 Durable response | EXTERNAL_REVIEW_REQUIRED (reviewer not authenticated) | C4 8-task run |
| D4-07 Segmentation and TLS | EXTERNAL_REVIEW_REQUIRED | B4 NET/TLS, C4 SG isolation |
| D4-08 Ledger integrity | **LIVE_EVIDENCE_MISSING** | No before/after ledger digest taken |

The mappings in [`frameworks/control_matrix.json`](../code/frameworks/control_matrix.json) are illustrative: NIST CSF 2.0, SP 800-53 Rev 5, CIS v8.1, OWASP LLM Top 10 **2025**. In that edition LLM06 is Excessive Agency. They are not conformity claims.

## Lab defects found (selected; full lists in each gate's submission)

| Gate | Defect | Status |
|---|---|---|
| B3 | No `logging.basicConfig` → proxy audit lines never reached CloudWatch | Fixed, redeployed |
| B4 | `b4_verify_aws_readonly.sh` queries egress via `IpPermissions` and prints inbound rules twice | Documented (F5) |
| B4 | Proxy correlation ID not passed into the MCP tools | Documented (F6) |
| C2 | Live CrewAI mode failed strict validation on every run (L1-L5); `model_copy` bypassed validators | Fixed |
| C3 | Invalid resume locked a case forever (H4); graph allowed restarting a terminal case (H5); model "LOW" skipped human review for HIGH evidence (H6) | Fixed |
| C4 | Shipped the unfixed C2/C3 code | Ported fixes |
| D1 | `verify()` accepted reordered, duplicate or unredacted records; input could self-assert `source_verified` | Fixed |
| D2 | Signed events dated 2000 or 2036 accepted (Q1); config could not read any lab log group (Q4) | Fixed |
| D3 | **Live checker PASSed forged or hand-typed evidence (A1-A3)** | Fixed: `--recollect` re-verifies via CloudWatch |
| D4 | Tests needed a report file not in the package; assessment accepted a flipped deny and deleted receipts (E2/E3); copied a "live" label (E1) | Fixed |

## Residual risks

1. **Only one of six layers signs its events.** The remaining service emitters are not built.
2. **The reviewer is an asserted string.** It needs an Entra on-behalf-of approval bound to an identity.
3. **Digest anchor is same-account and short-lived.** The evidence SHA-256 list is now in S3 Object Lock COMPLIANCE (1 day). Deleting it or weakening its lock was denied live, so regenerating the evidence no longer goes unnoticed while the lock holds. Production needs a separate audit account and longer retention.
4. **Signing-key lifecycle.** The demo key existed only in memory; the registry has no rotation, expiry or revocation.
5. **Ledger integrity is assumed, not measured.** There is no write tool, but no before/after reconciliation was done.
6. **Collector replay protection is per run only.**
7. **B3 TLS certificates expire 2026-12-28.**

## Recommended next actions

1. Add D2 signing emitters to the B3 proxy, OPA wrapper and MCP gateway, and to the C2/C4 tasks. Use managed keys and propagate one incident ID and one correlation ID (fixes F6).
2. Bind reviewer approval to an Entra principal.
3. Move the Object Lock anchor (done same-account, 1 day; [`p04-d4-anchor-receipt.txt`](p04-d4-anchor-receipt.txt)) to a separate audit account with longer retention.
4. Take a before/after ledger row digest around a live deny/allow run.
5. Rotate the B3 certificates before 2026-12-28, or tear down per Theo's direction: stacks only, keep ECR.

## Unverifiable claims (stated explicitly)

- I cannot prove the reviewer of any decision was a specific authenticated person.
- I cannot prove CloudWatch delivered every log line (`complete_log_delivery_proven=false`).
- I cannot prove that any event other than the D2 jwt events came from a particular service.
- I cannot prove the ledger was unchanged during testing.
- The D3 403, the ECS restart observation and the review rejection in the offline report are **modeled**, not observed.
- My artifact index lists the reviewer as `student-self-review-pending-instructor`: a self-review, not independent signoff.

## Artifacts (SHA-256, first 16 hex)

| File | SHA-256 |
|---|---|
| [p04-d4-assessment-with-artifacts.json](p04-d4-assessment-with-artifacts.json) | f31f557024250c9f |
| [p04-d4-assessment-synthetic.json](p04-d4-assessment-synthetic.json) | e11804c37a57d7c1 |
| [p04-d4-d3-offline-report.json](p04-d4-d3-offline-report.json) (the report assessed) | 2b6f54e35fdf42ed |
| [p04-d3-live-assessment.json](../../project04_gate_d3/evidence/p04-d3-live-assessment.json) | da32d27c5b11273b |
| [p04-d2-live.json](../../project04_gate_d2/evidence/p04-d2-live.json) | 2c49dd7bb46b57f9 |
| [p04-d4-SHA256SUMS.txt](p04-d4-SHA256SUMS.txt) (all 67 files, anchored in S3 Object Lock) | 9d80ec108e91ea93 |

## Reviewer signoff

- Reviewer principal: PENDING (instructor)
- Assessment date: 2026-12-21 (student self-assessment)
- Evidence references: `20261221/evidence/` (gate submissions, JSON artifacts, screenshots; **blur the email in the terminal prompt before sharing**)
- Final verdict: **EXTERNAL_REVIEW_REQUIRED; not live-verified end to end**
