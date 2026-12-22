# Project 04 Gate B2 - OAuth JWT Validation + OPA/Rego Authorization (submission)

**Student:** Jacques Payne
**Date:** 2026-12-20
**Scope:** offline implementation and local tests, as the gate README states. Nothing deployed to AWS in B2; ECS/TLS deployment belongs to B3.
**Data:** synthetic only. Tests use a throwaway 2048-bit RSA key generated at test time, a mock JWKS and a mock OPA API. No real IdP credentials.

## Test runs

| Run | Result | Evidence |
|---|---|---|
| `python -m pytest -q` (Python 3.12.8, fresh `.venv`) | **22 passed**, 1 warning (Starlette test-client deprecation in a dependency, not lab code) | [`p04-b2-01-pytest-22-passed.png`](p04-b2-01-pytest-22-passed.png) |
| `opa test policies -v` (OPA 1.23.3) | **PASS 4/4**: `test_valid`, `test_missing_scope`, `test_different_account`, `test_unknown_tool` | [`p04-b2-02-opa-test-4-of-4.png`](p04-b2-02-opa-test-4-of-4.png) |

## Acceptance criteria

| # | Criterion | Result | Where it is proven |
|---|---|---|---|
| 1 | Entitled principal can read its accounts; cannot read another account | **Met (offline)** | `test_valid`, `test_other_account` (pytest); `test_valid`, `test_different_account` (OPA). Policy `account_access` requires `account_id in principal.account_ids`; no wildcard. |
| 2 | Forged, expired, wrong-issuer, wrong-audience, unsupported-algorithm tokens get 401 | **Met** | `test_wrong_audience`, `test_wrong_issuer`, `test_expired`, `test_future_nbf`, `test_wrong_alg` (unsigned / `alg=none`), `test_missing_token`, `test_id_token_explicitly_rejected`, `test_malformed_roles_rejected`, `test_missing_client_identity_rejected` - all 401. Missing `banking:read` scope gives 403 (`test_missing_scope`). |
| 3 | Missing/unsupported tool, extra arguments and JSON batches rejected | **Met** | `test_unknown_tool`, `test_pydantic_extra` (an extra `sql: DELETE` field is rejected), `test_bad_payload`, `test_batch_disallowed`, `test_get_not_allowed` (405), `test_role_spoof`. |
| 4 | OPA undefined, down or malformed fails closed | **Met** | `test_opa_undefined_fails_closed`, `test_opa_outage_fails_closed`, `test_opa_list_response_fails_closed`. Proxy returns 503 `authorization_unavailable` (`b2/proxy.py:102`); Rego `default decision` is `DEFAULT_DENY`. |
| 5 | No raw client JWT forwarded upstream; `BANK_READ_TOKEN` stays independent | **Met** | `tests/test_b2.py:36` asserts the request forwarded to the A4 MCP server has no `authorization` header. Forwarded headers are limited to content-type, accept, MCP protocol version (`b2/proxy.py:120-122`). |
| 6 | Audit log has correlation ID, method, outcome and duration, never token or balance | **Met by code review; no automated test** | `b2/proxy.py:144-147` logs `correlation_id`, `subject_present` (boolean), `method`, `outcome`, `reason_code`, `duration_ms` only. No pytest asserts the log content, so this is reviewed, not tested. |
| 7 | `opa test` passes; a real MCP SDK client invokes a tool through the proxy | **Partly met** | OPA 4/4 passed. Live MCP SDK call through the proxy **not done**: it needs a real IdP issuing RS256 access tokens, which is the open instructor decision recorded in [`p04-b1-REVIEW-NOTE.md`](../../project04_gate_b1/evidence/p04-b1-REVIEW-NOTE.md). |
| 8 | Network controls prevent bypassing the proxy | **Deferred to B3** | README assigns ECS/security-group enforcement to B3. Locally the A4 server binds loopback only (`B2_LOOPBACK_ONLY=yes`, `127.0.0.1:8001`). |

## Policy summary ([`policies/banking.rego`](../code/policies/banking.rego))

Allow only when **all** hold: valid principal (subject, issuer, client_id present), `banking:read` scope, role `ledger_observer` or `fraud_investigator`, requested account in the token's `account_ids`, tool in `{get_account_summary, get_transaction_history}`, purpose in `{investigation, audit, operations}`. Anything else: `DEFAULT_DENY`. Roles and accounts come only from the verified token, never from tool arguments.

## Carried forward

- Gateway-to-bank still uses the A4 shared `BANK_READ_TOKEN`; B2 README and B3 both keep it (see B1 review note, follow-up 2).
- Live end-to-end test (criterion 7, second half) and bypass prevention (criterion 8) wait on the IdP decision and B3.
- No AWS resources created or changed in B2.
