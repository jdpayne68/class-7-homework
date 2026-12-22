# Project 04 Gate A2 - Two MCP Tools and a Private Banking Read Adapter (submission)

**Student:** Jacques Payne
**Date:** 2026-12-20
**Scope:** local only (tests use mocks and FastAPI TestClient; no AWS deployment in this gate)
**Data:** synthetic only
**Environment:** Python 3.12.8, pytest 9.2.0, mcp 2.4.0

## Results

| Check | Result | Evidence |
|---|---|---|
| Test suite | 10 passed, 0 failed, 0 skipped | [`p04-a2-01-pytest-10-passed.png`](p04-a2-01-pytest-10-passed.png), [`p04-a2-01-pytest-10-passed.txt`](p04-a2-01-pytest-10-passed.txt) |
| MCP tool list (real MCP client against the local gateway) | Exactly 2 tools: `get_account_summary`, `get_transaction_history`. Write/SQL-style tools: none | [`p04-a2-02-mcp-client-2-tools-only.png`](p04-a2-02-mcp-client-2-tools-only.png) |

## Definition of Done

| # | Item (from the gate README) | Result | How it was shown |
|---|---|---|---|
| 1 | Test suite passes | PASS | 10/10 passed |
| 2 | MCP tool list contains only two permitted reads | PASS | MCP client lists exactly the 2 read tools and no write or SQL tool |
| 3 | Invalid identifiers, limits, extra fields or malformed cursors fail | PASS | `test_account_strict` (string, boolean, 0, -1 ids refused), `test_history_bounds` (limits 0, 51, boolean refused), `test_extra_fields_rejected` (an extra `sql` field refused), `test_cursor_tamper_and_cross_account` (edited cursor and a cursor reused for another account refused), `test_invalid_pagination_rejected_before_db` (limit 51 gets 422 before any database call), `test_amount_contract` (3-decimal balance refused) |
| 4 | Missing/invalid backend service token gets 403; missing backend configuration fails closed | PASS for the token; PARTLY for configuration | `test_adapter_requires_token`: no token and a wrong token both get 403. `test_non_tls_remote_endpoint_denied`: a plain-HTTP remote backend is refused. No test removes the backend settings entirely, so "missing configuration" is shown only indirectly. |
| 5 | MCP cannot mutate RDS or invoke banking transfer endpoints | PASS | `test_gateway_has_no_transfer_route`: the gateway only sends GET requests and never calls `/v1/transfers`. The tool list has no write tool. |
| 6 | Independent DB role has SELECT-only grants; real DB proof required before deployment | PASS, proven in Gate A4 | Not testable in this local package (no database). In A4 the provision task logged `READ_ROLE_PROVISIONED` and the verify task logged `READ_ROLE_LEAST_PRIVILEGE_OK` against the real RDS database (A4 acceptance item 6). |
| 7 | Account and history reads against synthetic seeded records, with no ledger mutation | PASS, proven in Gate A4 | In A4 the private smoke task called both tools against the seeded Lab 03 database and logged `A4_PRIVATE_MCP_SMOKE_OK`; balances were unchanged after task replacement (A4 acceptance items 7 and 9). |

## Notes

- The gate README says these tests use mocks; database and end-to-end proof belongs to deployment. That is why items 6 and 7 point to Gate A4, which ran against the real Lab 03 RDS database.
- No code changes were needed in this gate.
