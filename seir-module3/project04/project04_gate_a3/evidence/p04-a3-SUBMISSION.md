# Project 04 Gate A3 - Correlated Audit Telemetry and Safe Denials (submission)

**Student:** Jacques Payne
**Date:** 2026-12-20
**Scope:** local only (no AWS deployment in this gate)
**Data:** synthetic only
**Environment:** Python 3.12.8, pytest 9.2.0, fresh `.venv` in the gate folder

## Results

| Check | Result | Evidence |
|---|---|---|
| Test suite | 17 passed, 0 failed, 0 skipped (the two adapter tests that need `psycopg` ran, not skipped) | [`p04-a3-01-pytest-17-passed-2-tools.png`](p04-a3-01-pytest-17-passed-2-tools.png) |
| MCP tool list | Still exactly 2 tools: `get_account_summary`, `get_transaction_history`. Write/SQL-style tools: none | same screenshot |

## Definition of Done

| # | Item (from the gate README) | Result | How it was shown |
|---|---|---|---|
| 1 | Pydantic rejects unknown audit fields | PASS | `test_audit_schema_forbids_secret_fields`: an audit event with an extra `token` field is refused |
| 2 | The gateway sends the same UUID that the bank read adapter returns | PASS | `test_audit_correlation_and_no_token_leak`: the gateway sends a UUID `X-Correlation-ID`, and the audit event records the same ID the backend returned |
| 3 | Only an authenticated service header can supply a trusted correlation ID | PASS | `test_adapter_correlation_and_anonymous_header_ignored`: without the service token the adapter returns 403 and replaces the caller's ID. `test_adapter_propagates_authenticated_id`: with the token, the caller's ID is kept. `test_uuid_header_validation`: non-UUID and newline-injected values are refused. |
| 4 | Backend 403/404/5xx failures return safe errors without internal payloads | PASS | `test_gateway_denial_is_sanitized`: a 403 whose body is `SECRET_BLOB` becomes the safe reason `UNAUTHORIZED`, and `SECRET_BLOB` appears in neither the error nor the logs |
| 5 | Invalid tool inputs fail before HTTP calls | PASS | `test_input_denied_without_backend_call`: the string id `"1001"` fails with `INVALID_INPUT` and the test fails if the backend is called at all |
| 6 | Audit logs contain no tokens, raw account data, SQL or URL query strings | PASS | `test_audit_correlation_and_no_token_leak`: neither the service token nor the balance `500.00` appears in the captured logs. Seen again live in Gate A4: gateway and bank records held only ids, outcome, status and timing (A4 acceptance item 8). |
| 7 | SELECT-only bank role and no financial write MCP tool are verified | PASS (tools here; DB role in Gate A4) | The tool list shows no write tool. The SELECT-only role was verified against real RDS in A4 (`READ_ROLE_LEAST_PRIVILEGE_OK`, A4 acceptance item 6). |
| 8 | Instructor records results of full integration tests and any deviations | For the instructor | Full integration ran in Gate A4; results are in [`p04-a4-SUBMISSION.md`](../../project04_gate_a4/evidence/p04-a4-SUBMISSION.md) |

## Notes

- The A2 tests are included in this package and still pass (10 of the 17).
- No code changes were needed in this gate.
- Later finding (Gate B4, F6): in the B3 stack the authorization proxy's correlation ID is not passed into the MCP tools, so proxy decisions cannot be joined to gateway/bank events by ID. A3's own correlation (gateway to bank) works as tested here.
