# Project 04 Gate A1 - Architecture Review Note

**Reviewer:** Jacques Payne
**Date:** 2026-12-20
**Document reviewed:** [`module3/project04/project04_gate_a1/architecture.md`](../code/architecture.md) (section 12, Gate A1 definition of done)
**Method:** each definition-of-done item checked against the A1 text, then against what Gates A2-A4 actually built and deployed (code, `infra/a4.yaml`, tests, and live AWS evidence in [`p04-a4-SUBMISSION.md`](../../project04_gate_a4/evidence/p04-a4-SUBMISSION.md)).

## Verdict

**A1 is accepted as the design baseline.** All 9 checklist items are addressed in the document. Building A2-A4 resolved one open decision (ADR-007). It also showed three places where the as-built system is weaker than A1 asks for. All three are already scheduled for Gate B and are listed under Follow-ups.

## Definition of done

| # | Item | Met in A1 doc? | As built (A2-A4) |
|---|---|---|---|
| 1 | Owner reviews doc and selects internal networking option (Service Connect vs internal ALB) | Partly. The doc leaves ADR-007 open "for A4". | **Resolved, but with a third option.** A4 uses **ECS service discovery via Cloud Map private DNS** (`seir.internal`, `ServiceRegistries` on both services), not Service Connect and not an internal ALB. It works and was proven by the private smoke test (`bank-read.seir.internal:8765`, `mcp.seir.internal:8000`). ADR-007 should be updated to record this choice. |
| 2 | Distinct task roles, security groups and endpoint plan for gateway and bank | Yes (section 9) | **Met.** Separate execution and task roles for MCP, Bank and Provision; McpSG, BankSG, SmokeSG; gateway task holds no DB secret (`test_no_read_credentials_in_gateway_task`, live task definition check). |
| 3 | Diagram shows where identity, authorization, validation and bank entitlement checks happen | Yes (sections 3 and 6) | Validation and service-to-service auth are built. The identity/policy box is a placeholder until Gate B, as the doc itself says. |
| 4 | Two tool contracts with bounded retrieval; new transaction-history endpoint tracked | Yes (section 5) | **Met.** Exactly 2 tools; strict Pydantic (`test_account_strict`, `test_extra_fields_rejected`); history limit bounded (limit 51 rejected with 422 before DB, `test_invalid_pagination_rejected_before_db`); signed cursor bound to the account (`test_cursor_tamper_and_cross_account`). |
| 5 | Unauthenticated MCP use and direct RDS reachability disallowed by design | Yes (sections 4 and 7) | **RDS: met.** DB SG 5432 allows only Lab03 app SG and BankSG; MCP has no path. **MCP client auth: partly met.** The gateway listener (`deployment/serve_mcp.py`) has no client authentication; access is controlled only by McpSG allowing SmokeSG. Section 7 says "an IP allowlist alone is not full authentication". Acceptable for a private classroom A4 with no public path, but it is a network control, not identity. See Follow-up 1. |
| 6 | Upgrade path from bootstrap controls to OIDC/OPA | Yes (section 7, Gate B seam; ADR-005) | Not yet implemented; expected in Gate B. |
| 7 | Negative tests for malformed input, unauthorized accounts, forged identity, prompt injection, backend outage | Listed in threat model (section 8) | **Mostly met.** Built: malformed input (`test_input_denied_without_backend_call`), missing or wrong service token (`test_adapter_requires_token`), forged or anonymous correlation header ignored (`test_adapter_correlation_and_anonymous_header_ignored`), sanitized backend denial (`test_gateway_denial_is_sanitized`), no transfer route (`test_gateway_has_no_transfer_route`). **Gaps:** no per-principal "unauthorized account" test (there is no end-user identity yet), and no explicit prompt-injection or bank-outage (timeout/503) test. See Follow-up 2. |
| 8 | Evidence plan captures IDs and policy decisions without secrets | Yes (section 10) | **Met for IDs.** Typed audit events carry correlation_id, outcome, reason_code, status and duration, and the same correlation_id appears in gateway and bank logs ([`p04-a4-05`](../../project04_gate_a4/evidence/p04-a4-05-correlated-logs-gateway-bank.png)). Audit schema forbids secret fields (`test_audit_schema_forbids_secret_fields`). No policy decision IDs yet because OPA is Gate B. |
| 9 | No existing financial write endpoint changed or exposed | Yes (sections 2 and 4) | **Met.** The bank adapter is a separate read-only service using the SELECT-only `seir_bank_reader` role (`READ_ROLE_LEAST_PRIVILEGE_OK`). Lab03 `POST /v1/transfers` untouched; balances unchanged through A4 (998.75 / 501.25). |

## Differences between A1 design and A4 build

| A1 says | A4 does | Assessment |
|---|---|---|
| ADR-007: Service Connect or internal ALB | Cloud Map DNS service discovery | Valid third option. Record it in ADR-007. |
| Two MCP tasks across two AZs (section 9) | `DesiredCount: 1` per service, subnets in both AZs | Fine for a cost-limited lab; not highly available. ECS replaced a stopped task in about 3 minutes with no data change (criterion 9). |
| Workload identity "rather than shared privileged bearer tokens" (section 7) | One shared 32+ character token (`SharedToken` secret, checked with `hmac.compare_digest`) between gateway and bank | Bootstrap control, read-only scope, stored in Secrets Manager. Replace in Gate B. |
| TLS at exposed boundaries | Plain HTTP inside the VPC (`test_private_http_host_allowlisted` only allows the exact private hosts) | Acceptable: no exposed boundary exists in A4. Revisit if any remote client is added. |
| Backend checks the caller's account entitlement (section 6) | Bank checks service identity only; any account ID the gateway sends is readable | Expected until end-user identity exists in Gate B. |

## Follow-ups for Gate B and later

1. **Add client authentication to the MCP listener** (OIDC token validation per section 7) so access no longer depends on security groups alone.
2. **Add the missing negative tests:** bank timeout or outage returns a sanitized 503 with no fallback, a prompt-injection-style string in a tool argument is rejected or treated as data, and (after Gate B) a principal reading another principal's account is denied.
3. **Replace the shared service token** with workload identity or per-service credentials, and add bank-side account entitlement.
4. **Update ADR-007** in [`architecture.md`](../code/architecture.md) to "Decided: Cloud Map private DNS service discovery (A4)".

## Evidence cross-reference

- A2-A4 test runs: [`p04-a2-01`](../../project04_gate_a2/evidence/p04-a2-01-pytest-10-passed.png) ([2](../../project04_gate_a2/evidence/p04-a2-01-pytest-10-passed.txt)), [`p04-a3-01`](../../project04_gate_a3/evidence/p04-a3-01-pytest-17-passed-2-tools.png), [`p04-a4-00`](../../project04_gate_a4/evidence/p04-a4-00-tests-23-passed-syntax-identity.png)
- Live deployment proof for items 2, 5, 8, 9: [`p04-a4-01`](../../project04_gate_a4/evidence/p04-a4-01-deploy-push-stack-complete.png) through [`p04-a4-07b`](../../project04_gate_a4/evidence/p04-a4-07b-services-no-public-ip-no-lb.png), summarized in [`p04-a4-SUBMISSION.md`](../../project04_gate_a4/evidence/p04-a4-SUBMISSION.md)
