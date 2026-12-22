# Project 04 Gate D3: Controlled Adversarial Investigation & End-to-End Evidence

Student: Jacques Payne  Date: 2026-12-21  Account: 111122223333, us-east-1
Scope: synthetic data only, my own lab account, no write tools, no scanning.

**Overall: offline path PASS. Live signed six-source acceptance is INCOMPLETE, as the README requires me to report it.** It fails because only the JWT source has a signing emitter. The other live requirements are covered by earlier gates' live evidence or marked PENDING (section 4).

## 1. Offline executable proof

| Check | Result |
|---|---|
| pytest | **83 passed**: 64 lab tests (D1 29 + D2 17 + D3 15 + acceptance 3) plus 19 of mine carried from D1/D2/D3 |
| Scenario | `agent.ledger-observer` → `get_account_summary(account 9999)`, entitled only to 1001. Result: `SYNTHETIC DENY 403`, 7 source signatures, manifest verified |
| Lifecycle | TOKEN_ACCEPTED → POLICY_DENIED → MCP_BLOCKED → ANALYSIS_RECORDED → REVIEW_PENDING → TASK_OBSERVED → REVIEW_REJECTED; `actions_executed=[]` |
| Honest claims | `cloud_origin_proven`, `actual_langgraph_checkpoint_tested` and `actual_mcp_policy_tested` are all False |
| Evidence overwrite | Second run to the same path refused |
| Authorized-account request | Refused ("D3 must exercise unauthorized account"), so a global-allow config can't pass as a security test |

**Negative tests (step 5):**
- N1: change one manifest event (OPA deny→allow): `verify=False`.
- N2: remove the OPA denial: checker FAIL, `manifest integrity invalid` and `missing OPA denial`.
- N3: cross-incident (wrong incident ID): rejected.
- N4: offline fixture report submitted to the live checker: FAIL.

Artifacts (SHA-256):
- [`p04-d3-offline-report.json`](p04-d3-offline-report.json) `0c8bb140…f6c0874d`
- [`p04-d3-live-assessment.json`](p04-d3-live-assessment.json) `da32d27c…f0fa34`
- [`p04-d2-live.json`](../../project04_gate_d2/evidence/p04-d2-live.json) `2c49dd7b…19e000`

## 2. Main finding: the live acceptance checker accepted forged evidence

As shipped, [`scripts/check_live_evidence.py`](../code/scripts/check_live_evidence.py) assesses a **JSON file** and trusts its contents. My probes, all on the original code:

| ID | Forgery | Original checker |
|---|---|---|
| A1 | Offline fixture receipts relabelled `transport: cloudwatch_iam` | **PASS** |
| A2 | Receipts with correct event IDs but wrong source, fake payload digest, made-up key | **PASS** |
| A3 | A hand-typed collection with **zero signatures** (events set `source_verified=true`, invented receipts) | **PASS** |

**Why it matters:** the checker exists to decide whether live evidence is genuine, and anyone who can edit a JSON file could make it say PASS.

**My fix:**
- A new `--recollect TRUST_CONFIG --start-ms --end-ms` mode re-reads CloudWatch itself through IAM and re-verifies every Ed25519 signature against the pinned keys.
- The assessment records `signatures_reverified`. File mode can never PASS.
- Each receipt must now match its manifest event: same source, and `payload_sha256` equal to the SHA-256 of the signed canonical event.
- 4 new tests: the 3 forgeries fail, and a positive control with genuine per-source signatures re-verified through the collector passes. All 4 fail on the original code.

**Step 6 of my run (live):** the checker ran as the read-only `d2-CollectorRole/d3-checker` session, re-read `/aws/ecs/seir-d2/jwt`, and re-verified the D2 signatures (`signatures_reverified=True`, sources `['jwt']`, 2 events). Result: **FAIL, exit 2**:
- nonempty quarantine (the 6 adversarial D2 lines)
- missing OPA, MCP, CrewAI, LangGraph and ECS sources and phases

This is the correct verdict: real signed coverage exists for 1 of 6 layers.

## 3. Other changes carried in

D3 shipped D2's original code. I ported my D1/D2 fixes (ordering, duplicates, redaction checked in verify, JWT redaction and refs, the future/replay window, `seir-m3-project04-*` log groups allowed). Lab packaging issue: README says "See `INSTRUCTOR.md`", but the file is not in the package.

## 4. Live acceptance cross-reference (README "Live manual test sequence" and negative tests)

| Requirement | Status | Evidence (live, measured) |
|---|---|---|
| Real IdP JWT, private HTTPS MCP call to account 9999 → policy deny | **PASS (B4)** | B4 live matrix 21/21 with an Entra v2 access token. OPA-01/03 denied the out-of-scope account; the proxy audit log has the deny reason codes |
| Bank adapter received no SELECT for the denied call | **PASS (B4)** | CloudWatch: 11 proxy denies, only 1 bank event (the single allowed call, correlation `432c96a7`) |
| Entitled account tested separately (no global deny) | **PASS (B4)** | OK-01 allowed; B3 positive smoke 8/8 |
| ID token / wrong audience rejected | **PASS (B4)** | JWT-01..05 |
| OPA stopped → fail closed | **PASS (B4)** | OPA-02/04 in-task outage run, with the live Entra token |
| Old A4 unauthenticated endpoint | **PASS** | A4 `McpService` desired 0 / running 0 (read today); B3 `retire_legacy_a4.sh` + verify passed |
| Private SG path, no public IPs | **PASS** | All 5 ECS services `assignPublicIp=DISABLED`. B3 GatewaySG accepts 8000 only from ClientSG; BankSG accepts 8765 only from GatewaySG. The only ALB is Lab03's own |
| TLS verification on the bank hop | **PASS (B4)** | TLS-01..03 |
| Checkpoint RDS separate from the ledger | **PASS (C4)** | `seir-m3-project04-c4-workflowdb-…` vs `seir-m3-lab03-gate02-database-…`; both private and encrypted. C4 task SG cannot reach the bank DB |
| HIGH incident paused, inspected from a new task, resumed, no replay, no financial action | **PASS (C4)** | 8 distinct ECS tasks (`25be29e5` start, `dfe0c61e` inspect, `ef80e911` resume REJECTED, `5181f904` duplicate start refused, `dcd42276` terminal resume refused); `actions_executed=[]` |
| Denied B3 attempt fed into C4 as the same incident | **PENDING** | B3→C4 ingestion is "not already wired" (README) |
| Separately authorized, authenticated reviewer | **PENDING** | C4 reviewer is an asserted label (`--reviewer instructor`) |
| Signed emitters in all six services; signed six-source CloudWatch collection | **INCOMPLETE** | Only the D2 jwt emitter exists; the checker returns FAIL (section 2) |
| Pre/post bank ledger integrity comparison | **PENDING** | Not measured. No write tool exists in B3/B4 (TOOL-01/02 refused unknown and write tools), but no before/after row digest was taken |
| Revoke entitlement → previously allowed access now denied | **PENDING** | Not run (would need an Entra app-role removal and token refresh) |
| Correlation ID propagated end to end | **PENDING** | B4 finding F6: the proxy correlation ID is not passed into the MCP tools |

## 5. What successful authentication vs authorization showed

In both the simulation and my B4 live run, the agent's token is **valid** (JWT allow) and the request is still **denied** (OPA deny: account outside its signed entitlements). The MCP gateway never forwards it, so there is no bank event.

Authentication answers "who is calling". Authorization answers "may this caller touch account 9999". Passing the first must never imply the second.

## Exception list

1. Live six-source signed trace: incomplete. Signing emitters still need to be added to the services.
2. B3→C4 incident ingestion: not wired.
3. Reviewer authentication: not implemented.
4. Ledger before/after digest: not taken.
5. Entitlement revocation test: not run.
6. End-to-end correlation ID: missing (F6).

Files:
- walkthrough [`p04-d3-walkthrough.sh`](../p04-d3-walkthrough.sh)
- [`p04_d3_negative.py`](../tools/p04_d3_negative.py)
- lab code [`adversarial/acceptance.py`](../code/adversarial/acceptance.py) and [`scripts/check_live_evidence.py`](../code/scripts/check_live_evidence.py)
- [`tests/test_d3_student_hardening.py`](../code/tests/test_d3_student_hardening.py), plus the D1/D2 ports
