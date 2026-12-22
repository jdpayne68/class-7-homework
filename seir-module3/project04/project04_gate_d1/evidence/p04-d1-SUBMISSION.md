# Project 04 Gate D1: Correlated Security Evidence Contracts

Student: Jacques Payne  Date: 2026-12-21  Scope: offline, synthetic fixture only, no AWS calls

## Definition of Done

| Item | Result | Evidence |
|---|---|---|
| Tests and CLI validation pass | PASS. 38 passed (29 lab + 9 mine); `build` then `verify` prints INTEGRITY OK, exit 0 | [p04-d1-01-walkthrough.png](p04-d1-01-walkthrough.png), steps 1, 2, 9 |
| Six-source timeline and correlation ID explained | PASS. See section 4 | step 3 |
| Tamper tests fail verification | PASS. OPA deny flipped to allow after hashing: INTEGRITY FAILURE, exit 2. AWS record deleted with event_count "fixed": INTEGRITY FAILURE | steps 4, 5 |
| At least one adversarially modified source/record rejected | PASS. A line claiming `source_verified=true` is refused, and no manifest is written. A smuggled `admin_override` field is refused (extra=forbid) | steps 6, 7 |
| Three missing provenance controls identified | PASS. See section 3 (five listed) | |

## 1. Pydantic v2 strict JSON parsing and unknown fields

- Every model inherits `Strict` with `extra='forbid', strict=True, validate_assignment=True`.
- **`extra='forbid'`:** any key not in the contract (for example `secret_header` or `admin_override`) is a ValidationError, so it can't be silently dropped or carried along.
- **`strict=True`:** no type coercion. `"true"` is not a bool and `"1"` is not an int. Enumerated `source` and `outcome` reject unknown values, and ref fields must match fixed character patterns.
- **Why lines go through `model_validate_json`:** in strict mode a Python `str` is not accepted for UUID or datetime. Strict JSON mode parses the JSON string forms of UUIDs and ISO timestamps as part of validation. Validating the raw line directly also means nothing is pre-parsed by looser code first.
- **Timezones:** a naive timestamp (no `Z` or offset) is refused, because ordering evidence across services needs a timezone.
- **Gotcha I hit in C2:** `model_copy(update=...)` skips validation. The pipeline therefore re-validates after redaction (`RawEvent.model_validate(safe.model_dump())`).

## 2. Changing any record breaks verification

- Each record's digest is `sha256(canonical({sequence, event, previous_sha256}))`.
- Canonical JSON means sorted keys, no extra spaces and ASCII escaping, so the same content always hashes the same.
- Changing any field of any event changes that record's digest. Because the next record embeds the previous digest, every later link breaks too, and `final_sha256` stops matching.
- Reordering breaks the sequence numbers. Deleting a record breaks `event_count` or the chain (step 5).
- **What I found (P1):** `generated_at` is NOT inside the hash. It can be edited without detection. It is manifest metadata, not evidence, but a production design should hash the header too.

## 3. Source identity must come before ingestion; a hash chain can be regenerated

- **What a hash chain proves:** only that a fixed file hasn't changed since someone computed its digests. It says nothing about who created the events, or whether they were true when they were logged.
- **Step 8 shows the attack.** Anyone holding the full dataset can rewrite OPA's `deny` to `allow`, rerun `build`, and get a manifest that prints **INTEGRITY OK**. Only the final digest differs (`5219f67b…` vs `cc0da362…`). The original is detectable only if a copy of the true digest is kept somewhere the forger cannot write.
- **So source identity must be established at collection time, by the transport, not claimed inside the record.** Once a record is in the pipeline, `source_verified` is just a field anyone can type.

**Five provenance controls missing before this could count as production audit evidence:**
1. **Authenticated source delivery.** Each source writes through its own IAM identity to CloudWatch Logs or CloudTrail (B3/B4/C4 already log this way). The adapter reads from that AWS API instead of a hand-made JSONL file.
2. **An external digest anchor.** Write the final digest (or the whole manifest) to S3 with Object Lock in compliance mode, in a bucket the pipeline's role cannot delete from, ideally in another account. CloudTrail log-file validation is the AWS-native equivalent for API events.
3. **Signatures, not just hashes.** Sign the manifest with a KMS asymmetric key, so a valid manifest proves which identity produced it. A hash proves only consistency.
4. **A real correlation ID end to end.** In B4 I found (F6) that the proxy's correlation ID is not passed into the MCP tools, so MCP and bank events can't be joined to the JWT/OPA decision by ID today.
5. **An authenticated human reviewer.** C4's `--reviewer instructor` is an asserted label. The LangGraph approval event needs an identity-bound decision (Entra token).

## 4. Tracing the denied account request (incident `e90f70bf…`, correlation `d8e56740…`)

| # | Time | Layer | Event | Meaning |
|---|---|---|---|---|
| 1 | 12:00:00 | JWT | token_verified / allow | `agent.ledger-observer` has a valid token with read scope. Authentication passed |
| 2 | 12:00:01 | OPA | account_denied / deny | Policy denies `account/9999`, which is outside the agent's assigned accounts. Authorization failed |
| 3 | 12:00:02 | MCP | tool_call_blocked / deny | `get_account_summary` never reached the bank. The deny was enforced before any banking read |
| 4 | 12:00:03 | CrewAI | specialist_report / info | Security specialist flags the unauthorized account attempt |
| 5 | 12:00:04 | LangGraph | awaiting_review / info | Checkpoint saved; the case is paused for a human (same pattern as my C4 run) |
| 6 | 12:00:05 | AWS | ecs_task_observed / info | Platform observation of the task (synthetic) |

This matches what I measured live in B3/B4: test JWT-03 and the OPA tests denied `account.9999`-style requests at the proxy with reason codes, and no bank event was produced. The live trail lacked one shared ID across all layers (control 4 above).

## 5. Records missing for a real end-to-end banking demonstration (plan for D2–D4)

| Missing record | Where it actually exists | Gate |
|---|---|---|
| JWT verification decision | B3 gateway proxy audit lines (CloudWatch `seir-m3-project04-b3-GatewayLogs-*`) | D2 adapter |
| OPA decision with reason code | Same proxy audit stream (reason code is logged) | D2 |
| MCP tool call and bank TLS call | B3 MCP and bank log streams. Needs the F6 correlation fix to join them | D2 (fix) |
| CrewAI report | C2 report JSON (only when the live mode runs) | D2 |
| LangGraph transitions | C4 checkpoint rows in RDS plus C4 task logs (`seir-m3-project04-c4-LogGroup-*`) | D2 |
| AWS control-plane events | CloudTrail (RunTask, GetSecretValue by the execution role) | D2/D3 |
| Anchored digest and signature | Not built yet: S3 Object Lock + KMS sign | D4 |

D2 must not invent a correlation ID where a source lacks one. Those joins should be documented as unverified (per [architecture.md](../code/architecture.md)).

## Changes I made to the lab code

My adversarial probes found 8 gaps. I fixed the ones the verifier should own, and kept the regeneration limit as a documented test. All 8 new fix tests failed on the original code. Lab tests are unchanged and all still pass.

| ID | Gap found | Change |
|---|---|---|
| P2 | An input line could assert `source_verified=true`. [architecture.md](../code/architecture.md) says untrusted values must not set it | `decode_line` refuses it; `verify` rejects any manifest claiming it |
| P4 | `verify` accepted a chain rebuilt in reverse time order | `verify` enforces UTC time + event_id ordering |
| P5 | `verify` accepted duplicate event IDs | `verify` enforces uniqueness |
| P6 | `verify` accepted an unredacted `password=` summary in a hand-built manifest | `verify` requires `redact(summary) == summary` |
| P7 | Redaction missed `Bearer:` and bare JWTs (`eyJ…`) | Regex extended |
| P8 | A raw JWT fits the ref-field character set | Ref fields reject JWT-shaped values |
| P1 | `generated_at` not hashed | Documented, not changed |
| P3 | Full regeneration passes verify | Documented as a limitation test; needs an external anchor (control 2) |

Still not covered: prose such as "balance is 900000 cents" or `pwd=` is not redacted. The README is right that redaction is best-effort and not DLP. The real control is not putting such data into evidence at all.

Files: [`evidence/contracts.py`](../code/evidence/contracts.py), [`evidence/pipeline.py`](../code/evidence/pipeline.py), [`tests/test_student_hardening.py`](../code/tests/test_student_hardening.py). Walkthrough: [`p04-d1-walkthrough.sh`](../p04-d1-walkthrough.sh).
