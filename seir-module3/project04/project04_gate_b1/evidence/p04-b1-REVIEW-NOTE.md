# Project 04 Gate B1 - Identity Architecture Review Note

**Reviewer:** Jacques Payne
**Date:** 2026-12-20
**Document reviewed:** [`module3/project04/project04_gate_b1/architecture.md`](../code/architecture.md) (section 8, Gate B1 definition of done)
**Method:** each definition-of-done item checked against the B1 text, against the live A4 deployment it builds on ([`p04-a4-SUBMISSION.md`](../../project04_gate_a4/evidence/p04-a4-SUBMISSION.md)), and against what the B2 and B3 lab folders implement.

## Verdict

**B1 is accepted as the identity design, with one decision left open for the instructor:** which identity provider (IdP) issues the access tokens. Everything else in the checklist is specified. B1 also fixes the gaps flagged in the A1 review (no client authentication on the MCP listener, a shared service token, no per-account checks) by assigning each one to a later gate.

## Definition of done

| # | Item | Met? | Notes |
|---|---|---|---|
| 1 | Identity and trust-boundary diagram reviewed | **Yes** | Section 2 diagram shows the client, authorization server, gateway as OAuth resource server, OPA decision point, bank adapter with its own identity, and SELECT-only RDS. Matches the deployed A4 path (gateway -> `bank-read.seir.internal:8765` -> RDS). |
| 2 | IdP integration and separate resource audiences selected | **Partly - instructor decision needed** | B1 requires an "instructor-managed IdP" and deliberately does not name one. B2 tests use a mock signer only. B3 needs a real issuer, JWKS URL and audience (`McpIssuer`, `McpJwksUrl`, `McpAudience` parameters in `infra/b3.yaml`), and the IdP must put signed `roles`, `scope`, `account_ids` and `client_id` claims in RS256 **access** tokens. Separate audiences for gateway and bank are required in principle (section 3), but no concrete audience values are chosen yet. |
| 3 | Access token verification rules and discovery endpoints specified | **Yes** | Signature, issuer, `aud`, `exp`, `nbf`, scopes, pinned algorithms, no `alg=none`, ID tokens rejected, check on every HTTP request, RFC 9728 protected-resource metadata. B2 has a test for each (`test_wrong_audience`, `test_wrong_issuer`, `test_expired`, `test_future_nbf`, `test_wrong_alg`, `test_id_token_explicitly_rejected`, `test_metadata`). |
| 4 | Gateway-to-bank identity distinct; token passthrough forbidden | **Yes, as a rule** | Section 1 and section 3 forbid forwarding the client token. B4 lists a passthrough test. **Timing mismatch:** B1 section 7 says B2 replaces the shared gateway-to-bank secret, but the B2 README defers that to B3, and B3 still injects `BANK_READ_TOKEN` from `SharedTokenArn` (its README calls the static shared secret a classroom shortcut). So the A4 shared token survives through B3. |
| 5 | Account-level authorization at both gateway and adapter | **Specified; adapter side not built yet** | Gateway side: B2 OPA policy needs `banking:read`, a known role and an explicit `account_ids` grant (`test_other_account`, `test_role_spoof`). Adapter side: B1 section 5 requires it as defense in depth, but the B3 `bank_read` code has no account entitlement check. It still trusts the gateway's service token for any account. |
| 6 | Pydantic contracts and audit fields approved | **Yes** | `AuthenticatedPrincipal` (stores `token_id_hash`, never the raw JWT), `ToolAuthorizationRequest`, `PolicyDecision`, `AuditEvent` with hashed subject and resource. Strict mode with extra fields forbidden. Correctly notes Pydantic does not verify JWT signatures. A4 audit events already carry `correlation_id`; B adds `decision_id` and `policy_version`. |
| 7 | Known A4 shortcomings documented, no unsupported production claims | **Yes** | Names the A4 shared bootstrap credential, the plaintext internal hop and the legacy Lab03 public HTTP ALB. States the document certifies nothing. |
| 8 | B2 negative test matrix ready | **Yes** | Section 6 threats map to B2 tests: wrong audience/issuer, expired, future `nbf`, wrong algorithm, missing token, other account, missing scope, unknown tool, role spoofing, batch requests, bad payload, GET not allowed, extra fields, OPA undefined/outage/list response all fail closed. B2 has 22 tests. |

## Open decision for the instructor

**Which IdP issues the MCP access tokens for B3?** Requirements from B2/B3:
- RS256-signed JWT **access** tokens (opaque tokens are not supported)
- HTTPS issuer and JWKS URL reachable from the private subnets through the lab NAT
- A dedicated audience for the MCP gateway
- Signed custom claims: `roles`, `scope`, `account_ids`, `client_id` or `azp`

Candidates to raise with Theo: Amazon Cognito (custom access-token claims need a pre-token-generation trigger) or Microsoft Entra ID (roles and scopes are native; `account_ids` would need a custom claim). Do not mint tokens in the gateway.

## Follow-ups

1. Get the IdP decision and the issuer, JWKS and audience values from the instructor before B3 deploys.
2. Correct the B1 section 7 timeline, or note in B2/B3 evidence, that the shared gateway-to-bank token is retired after B3, not in B2.
3. Track the adapter-side account entitlement check as an open item for B3/B4. Until it exists, account scoping is enforced only at the gateway (OPA).
4. Confirm the passthrough test in B4 checks that the gateway-to-bank request never carries the client's `Authorization` header.

## Evidence cross-reference

- A4 baseline and its known gaps: [`p04-a4-SUBMISSION.md`](../../project04_gate_a4/evidence/p04-a4-SUBMISSION.md), [`p04-a1-REVIEW-NOTE.md`](../../project04_gate_a1/evidence/p04-a1-REVIEW-NOTE.md)
- B2 test inventory: `project04_gate_b2/tests/test_b2.py`, `project04_gate_b2/policies/banking.rego`, `banking_test.rego`
