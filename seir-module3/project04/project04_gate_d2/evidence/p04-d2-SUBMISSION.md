# Project 04 Gate D2: Authenticated Source Collection & Evidence Provenance

Student: Jacques Payne  Date: 2026-12-21  Account: 111122223333, us-east-1

## Instructor acceptance checklist

| Item | Result | Evidence |
|---|---|---|
| 46 Python tests pass, including D1 regressions | PASS. 46 lab tests plus 13 of mine = **59 passed** | [p04-d2-01-live-collect-iam-scope.png](p04-d2-01-live-collect-iam-scope.png) |
| Explain why IAM-signed CloudWatch reads do not authenticate log messages | PASS. See section 1 | |
| Corruption, unknown keys, source spoofing, duplicate IDs and unsigned B3 logs never become source-verified | PASS, **live in CloudWatch**: 6 of 8 adversarial lines quarantined, and all **53 real unsigned B3 proxy lines** quarantined (0 verified) | screenshot, steps 5 and 6; [p04-d2-live.json](p04-d2-live.json), [p04-d2-b3-unsigned.json](p04-d2-b3-unsigned.json) |
| Independently managed public-key enrollment + one real signed emitter | PASS (classroom scope). The emitter signs with an Ed25519 key that exists only in memory and writes to CloudWatch through a write-only role. Only the public key is enrolled, in [`operator-trust.json`](../d2-config/operator-trust.json) (outside Git) | step 2 |
| Collector IAM read-only scope + log group allowlist | PASS. Collector role: `logs:FilterLogEvents` on 2 groups only. Live AccessDenied for put-log-events, filter on the C4 group, describe-log-groups, s3 ls, delete-log-group | step 7 |
| Real IdP/OIDC/MCP/OPA end-to-end incident through signed logs | **PENDING.** The B3 emitters do not sign envelopes yet; that needs service instrumentation (D3) | |
| D1 manifest digests, receipt counts, completeness, retention | PARTIAL. Manifest re-verified offline (`verify=True`, final `f8dbb477…`); 2 receipts for 2 verified events; group retention 7 days. `complete_log_delivery_proven=false` and `cloud_origin_proven=false` stay false, correctly | |
| Unverified runtime dependencies recorded as pending | PASS. See section 5 | |

## 1. Why an IAM-signed CloudWatch read does not authenticate the messages

- **What SigV4 proves:** the boto3 `FilterLogEvents` call is signed with SigV4 and sent over TLS. That proves to AWS that **my collector role** is allowed to read the group, and that the response wasn't altered in transit.
- **What it does not prove:** who wrote each line. Any principal with `logs:PutLogEvents` on that group can write anything: a compromised task, an over-permissioned role, or an admin. CloudWatch stores lines as opaque text.
- **What closes the gap:** emitter authentication. Each line carries an Ed25519 signature over the canonical event, made with a key bound to exactly one source in a pinned registry.

The live run shows the difference:
- The **unsigned** line (#4) is in the same IAM-protected log group as the two valid lines, and was still quarantined.
- **All 53 B3 proxy lines** are genuine output from my real B3 gateway, yet none count as verified, because nothing proves who wrote them.

## 2. Live run (2026-12-21, stack `seir-m3-project04-d2`)

**Setup.** I deployed [`infra/p04-d2-collector.yaml`](../infra/p04-d2-collector.yaml):
- log group `/aws/ecs/seir-d2/jwt` (7-day retention)
- **EmitterRole:** `CreateLogStream` and `PutLogEvents` on that group only
- **CollectorRole:** `FilterLogEvents` on that group and the B3 gateway group only

Both roles can be assumed only by `user/JPAdmin`. The writer and the reader are separate identities.

**Emitter:** wrote 8 lines to stream `jwt/emitter-1797913756`, for incident `ad576728-8509-4ffd-97db-7e03e55ca495`, key `jwt.live-2026-12`.

| # | Line | Collector result |
|---|---|---|
| 1 | Valid signed `token_verified/allow` | **verified**, receipt `090a466b…` |
| 2 | Valid signed `token_rejected/deny` | **verified**, receipt `ae2934fe…` |
| 3 | Signed, then outcome changed deny→allow | quarantined (signature fails) |
| 4 | Unsigned B3-style JSON | quarantined (ValidationError, not an envelope) |
| 5 | Signed by a key that was never enrolled | quarantined (signature fails) |
| 6 | Replay of #1 | quarantined (duplicate event ID) |
| 7 | Validly signed but dated +1 day | quarantined (my Q1 fix) |
| 8 | OPA event signed with the jwt key | quarantined (configured-source/key binding) |

**Collector results:**
- Strict mode exits **2**, because the quarantine is not empty. The README's rule is "do not claim a successful end-to-end audit when quarantine is nonempty", and the tool enforces it.
- With `--allow-quarantine`: 2 verified, 6 quarantined, 1 manifest (2 events, `all_sources_verified=True`).
- Quarantine entries hold only a SHA-256 digest, a locator and the error type. A grep for the attack text, `mcp_auth_proxy`, `eyJ` and `Bearer` found **no raw log bodies** in any output.

**Real B3 legacy logs:** window `1797905700000–1797906800000` (my B4 live-matrix run), prefix `proxy/`. Result: **53 lines, 0 verified, 53 quarantined.** This is the README's required behavior: "Existing B3 JSON logs ... must be quarantined, not silently upgraded."

## 3. Gaps I found and changes I made

| ID | Gap | Change |
|---|---|---|
| D1 carry | D2 shipped the original, unfixed D1 `evidence/` code | Ported my D1 fixes (ordering, duplicate IDs, redaction checked in verify, JWT redaction, JWT-shaped refs). Not ported: D1's "reject any `source_verified=true`" rule, because in D2 the collector legitimately sets it after signature verification |
| Q1 | A validly signed event dated 2036 or 2000 was accepted as verified, so a key holder could pre-date or back-date evidence | `TrustRegistry.verify` rejects events more than 5 minutes in the future. For CloudWatch runs, `ingest_lines` rejects events outside the query window ±5 minutes |
| Q4 (lab bug) | `read_config` only allowed `/aws/ecs/...` groups, but every lab CloudFormation stack creates `seir-m3-project04-...` groups, so the real B3/C4 logs could not be collected | Allow `/aws/ecs/` or `seir-m3-project04-`; anything else is still refused (tested) |
| Q2/Q3 | `verify()` accepts a hand-built manifest claiming `all_sources_verified=true` with no signatures, and manifests don't reference their receipts | **Documented, not fixed** (test `test_verified_flag_alone_is_not_proof_d2`). Proof lives only in the receipts. D4 should sign the manifest+receipts bundle and anchor it |

All 10 new behavior tests failed on the original code. The 3 that pass either way record limitations or check the allowed clock skew.

## 4. Threat model notes from doing it live

- **Key custody is the whole game.** The signature proves possession of a pinned key, not that a specific ECS task or person produced the event. My emitter key lived only in process memory and was discarded. That's good for a demo, but it means nobody can emit as `jwt.live-2026-12` again. A real service needs a managed key: KMS asymmetric `SIGN_VERIFY` keys support ECC_NIST_P256 rather than Ed25519, so either the envelope algorithm changes or keys live in Secrets Manager. Rotation should also log a key-change event.
- **The registry has no validity windows.** There is no `not_before`, `not_after` or `revoked` field, so a compromised key's events stay "verified" forever.
- **Replay across runs.** Duplicate detection covers one collection run only. A durable seen-ID store is needed, and my window check limits the replay surface.
- **Completeness.** A clean run proves nothing about lines that were never written, or were dropped by the agent. Both claims stay `false`.

## 5. Pending (not passed)

- Signed emitters inside the real B3 proxy, OPA wrapper, MCP gateway, CrewAI and LangGraph (C4) services, with incident ID propagation. The B4 finding F6 (correlation ID not passed into MCP tools) also blocks a true end-to-end join.
- Managed signing keys plus a key-rotation and revocation registry.
- A signed manifest+receipts bundle with an external anchor (S3 Object Lock): D4.

## Resources and cost

- Stack `seir-m3-project04-d2`: 1 log group (7-day retention) and 2 IAM roles, about $0.
- Files: [`p04-d2-collector.yaml`](../infra/p04-d2-collector.yaml), [`p04-d2-live.sh`](../p04-d2-live.sh), [`p04_d2_emit.py`](../tools/p04_d2_emit.py), [`p04_d2_summary.py`](../tools/p04_d2_summary.py), and `20261221/d2-config/`, which holds public keys only and is not committed.
- Lab code changed: `evidence/{contracts,pipeline,provenance}.py`, `collectors/{ingest,cli}.py`. Added tests: [`tests/test_d1_student_hardening.py`](../code/tests/test_d1_student_hardening.py), [`tests/test_d2_student_hardening.py`](../code/tests/test_d2_student_hardening.py).
