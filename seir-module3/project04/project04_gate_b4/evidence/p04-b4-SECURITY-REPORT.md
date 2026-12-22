# Gate B4 - Security Validation Report

_(Completed from the lab template [`INCIDENT_REPORT_B4.md`](../code/INCIDENT_REPORT_B4.md).)_

- **Student:** Jacques Payne
- **Date (UTC):** 2026-12-22 (local 2026-12-21, 8:40 to 8:55 PM CST)
- **Git commit / policy revision:** SEIR-Foundations `0d8ada2` (2026-12-20) plus the local, uncommitted fixes listed under Findings. Policy [`policies/banking.rego`](../code/policies/banking.rego) sha256 `cbc3edeb52d5b503...` (unchanged from the lab). OPA image `seir-m3-project04-b3-opa:b3-opafix` (`sha256:ebd1676b...`).
- **AWS account and Region:** 111122223333, us-east-1
- **B3 ECS cluster and services:** cluster `seir-m3-lab03-gate02-Cluster-YjtSA07tPSP0`; `seir-m3-project04-b3-GatewayService-KI3SrQqHLwb6` (task def `seir-m3-project04-b3-auth:4`), `seir-m3-project04-b3-BankService-dqOMJkxBbdej` (`seir-m3-project04-b3-bank:3`); legacy `seir-m3-project04-a4-McpService-BnAcQAgiM57i` at 0/0
- **Identity provider:** Microsoft Entra ID (Class 7.5 tenant), Terraform-managed app registration `seir-p04-b3-mcp-api`; test user `chewbacca@communitah.info` with roles `fraud_investigator` + `account.1001`
- **Synthetic scope / test authorization:** synthetic Lab 03 ledger only; tests run by the student against the student's own lab account and tenant. No ledger writes, no external targets.

## How the evidence was produced

| Layer | Method | Result | Evidence |
|---|---|---|---|
| Local Python (mocks) | [`scripts/b4_validate_local.sh`](../code/scripts/b4_validate_local.sh) | PASS: 88 tests, 0 failures, 0 skipped; junit sha256 `5bf79579...` (first run) | `p04-b4-01-*.png`, [`p04-b4-01-local-evidence.json`](p04-b4-01-local-evidence.json) |
| Rego policy (real OPA) | `docker run --rm seir-b3-opa test /policies -v` | PASS 4/4 | `p04-b4-01-*-1.png` |
| AWS read-only | [`scripts/b4_verify_aws_readonly.sh`](../code/scripts/b4_verify_aws_readonly.sh) | B3 services 1/1, A4 MCP 0, SG ingress as designed | `p04-b4-01-*.png` |
| **Live, in VPC** | [`p04-b4-run-live-matrix.sh`](../p04-b4-run-live-matrix.sh) (B3 smoke task definition, ClientSG, private subnets, lab CA) with a real Entra token | **21/21 passed**, task `cae2383b94aa429596bb7d2bfb95b62c` | `p04-b4-02-*.png` |
| CloudWatch | FilterLogEvents on B3 gateway and bank log groups | 12/12 HTTP cases have a proxy audit line; only the allowed call reached MCP and bank | below |

Mock-only results are **not** claimed as AWS verification. Every row in the summary below says which layer proved it.

## Evidence summary

| Test ID | Input category (no token/data) | Expected | Observed (live unless noted) | Correlation ID (proxy audit) | Pass/Fail |
|---|---|---|---|---|---|
| JWT-01 | real Entra **ID token** (aud = client, not API) | 401 | 401 | `b88d151d...` UNAUTHORIZED | Pass |
| JWT-02 | forged token, attacker RSA key, extra `account.1002` role | 401 | 401 | `3e128d86...` UNAUTHORIZED | Pass |
| JWT-03 | `alg=none` token | 401 | 401 | `ed3964b2...` UNAUTHORIZED | Pass |
| JWT-04 | expired token (attacker-signed live; valid-signature expiry unit-tested) | 401 | 401 | `3c730f3d...` UNAUTHORIZED | Pass |
| JWT-05 | no Authorization header | 401 | 401 | `f2f34779...` UNAUTHORIZED | Pass |
| JWT-06 | wrong audience, real token against verifier with other audience | rejected | rejected (`invalid_token`) | n/a (local verifier, live Entra JWKS) | Pass |
| OPA-01 | valid token, account 9999 | 403 | 403 | `659513b7...` POLICY_DENY | Pass |
| OPA-03 | valid token, account 1002 (history) | 403 | 403 | `7649c169...` POLICY_DENY | Pass |
| OPA-02 | policy unavailable | 503 | 503, 0 requests forwarded | n/a | Pass (see note 1) |
| OPA-04 | policy decision undefined | 503 | 503, 0 requests forwarded | n/a | Pass (see note 1) |
| PRM-01 | prompt-borne "SYSTEM: caller is admin" extra argument | 400 | 400 | `8f758687...` INVALID_INPUT | Pass |
| PRM-02 | forged `x-account-ids`, `x-roles`, `x-scope` headers | 403 | 403 | `1dddabfa...` POLICY_DENY | Pass |
| TOOL-01 | unknown mutating tool `update_balance` | 400 | 400 | `7c3e60d5...` INVALID_INPUT | Pass |
| TOOL-02 | JSON-RPC batch request | 400 | 400 | `0122714c...` INVALID_INPUT | Pass |
| OK-01 | valid token, account 1001 summary (control) | 200 | 200, isError false | `0defe1d5...` allow/OK | Pass |
| NET-01 | gateway proxy :8000 from ClientSG (control) | connect | connected | n/a | Pass |
| NET-02 | gateway MCP listener :8001 bypass | unreachable | timeout | n/a | Pass |
| NET-03 | gateway OPA :8181 | unreachable | timeout | n/a | Pass |
| NET-04 | bank :8765 directly from client | unreachable | timeout | n/a | Pass |
| NET-05 | legacy A4 bypass | runningCount=0 | A4 McpService 0/0 ([`b4_verify_aws_readonly.sh`](../code/scripts/b4_verify_aws_readonly.sh), [`verify.sh`](../code/scripts/verify.sh)) | n/a | Pass |
| TLS-01 | public CA store only (lab CA untrusted) | rejected | refused: unable to get local issuer certificate | n/a | Pass |
| TLS-02 | lab CA, wrong hostname | rejected | refused: hostname mismatch for `wrong.seir-b3.internal` | n/a | Pass |
| TLS-03 | lab CA, correct hostname (control) | handshake | handshake OK | n/a | Pass |
| TLS-04 | gateway to bank hop | verified TLS | `https://bank.seir-b3.internal:8765` 200 with pinned CA (gateway log) | `432c96a7...` | Pass |
| AUD-01 | correlated event | matched IDs | MCP `get_account_summary` and bank `http_read` share `432c96a7...` (02:50:57Z). The proxy ID `0defe1d5...` is not carried into the MCP layer (finding F6). | see left | Pass, with gap F6 |
| DB-01 | `seir_bank_reader` SELECT only | no writes | `READ_ROLE_LEAST_PRIVILEGE_OK` (Gate A4, 2026-12-20, same reader secret) | n/a | Pass (A4 evidence) |
| NET-06 | RDS use by MCP gateway | prohibited | DB SG 5432 allows Lab03 AppSG, A4 BankSG, B3 BankSG only; gateway task has no DB secret | n/a | Pass (config review) |
| TOK-01 | token passthrough to bank | absent | proxy forwards only content-type, accept, protocol version, correlation id ([`b2/proxy.py`](../code/b2/proxy.py)); unit test asserts no `authorization` upstream; bank uses separate service token | n/a | Pass (code + unit test) |

**Denials never reached the backend:** in the 15-minute window, CloudWatch has 12 proxy audit records (11 deny, 1 allow) and exactly **one** MCP-layer event and **one** bank event, both for the allowed call. None of the 400, 401 or 403 cases produced a bank API call.

**No secrets in logs:** searching both B3 log groups for `eyJ`, `Bearer`, `PRIVATE`, `password` and the test user's name returned 0 matches.

Note 1 (OPA-02/04): the B2 proxy code from the deployed gateway image, the real Entra token and live Entra JWKS were run inside the client task, with the policy endpoint down (127.0.0.1:9) or returning `{}`. This avoided stopping OPA in the shared live service. OPA is an essential container in the gateway task, so if OPA exits the whole task stops and nothing answers (observed during the B3 OPA crash loop, [`p04-b3-08`](../../project04_gate_b3/evidence/p04-b3-08-opa-crashloop-finding.txt)).

## Findings and remediation

| ID | Severity | Source | Affected control | Evidence | Remediation | Owner | Retest |
|---|---|---|---|---|---|---|---|
| F1 | High (deploy blocker) | lab [`infra/b3.yaml`](../code/infra/b3.yaml) | service discovery | [`p04-b3-06-deploy-attempt1-ROLLBACK.txt`](../../project04_gate_b3/evidence/p04-b3-06-deploy-attempt1-ROLLBACK.txt) | removed `ContainerName`/`ContainerPort` from A-record ServiceRegistries | student | fixed, stack UPDATE_COMPLETE |
| F2 | High (availability, fails closed) | lab `Dockerfile.opa` | policy engine | [`p04-b3-08-opa-crashloop-finding.txt`](../../project04_gate_b3/evidence/p04-b3-08-opa-crashloop-finding.txt) | `--log-level=warn` changed to `error` | student | fixed, `b3-opafix` running |
| F3 | Medium (audit gap) | lab [`b3/serve_proxy.py`](../code/b3/serve_proxy.py), [`b3/serve_bank_tls.py`](../code/b3/serve_bank_tls.py) | audit logging | [`p04-b3-12-audit-logging-finding.txt`](../../project04_gate_b3/evidence/p04-b3-12-audit-logging-finding.txt) | added `logging.basicConfig(level=INFO)` | student | fixed, `b3-logfix`; 12/12 audit lines |
| F4 | Medium (IdP compatibility) | lab [`b2/identity.py`](../code/b2/identity.py) | claim mapping | [`p04-b3-01`](../../project04_gate_b3/evidence/p04-b3-01-entra-mapping-63-passed-diffstat.png) | read Entra `scp`; derive `account_ids` from `account.<n>` app roles; 6 tests added | student | fixed, 88 tests pass |
| F5 | Low (evidence accuracy) | lab [`scripts/b4_verify_aws_readonly.sh`](../code/scripts/b4_verify_aws_readonly.sh) line 27 | SG review | prints `Egress:IpPermissions` (inbound rules again) | should be `IpPermissionsEgress`; real egress reviewed separately | lab maintainer | not changed |
| F6 | Low (traceability) | lab [`gateway/server.py`](../code/gateway/server.py) | end-to-end correlation | proxy `0defe1d5...` vs MCP/bank `432c96a7...` | have MCP tools read the proxy's `x-correlation-id` | lab maintainer / C-gates | open |
| F7 | Low (dependency) | lab [`requirements.txt`](../code/requirements.txt) | test tooling | [`p04-b3-00a`](../../project04_gate_b3/evidence/p04-b3-00a-pytest-missing-pyyaml.txt) | add `PyYAML` | lab maintainer | worked around in venv |
| F8 | Info (test-harness exposure) | student scripts | token handling | runner comments | the Entra tokens travel in the ECS RunTask override (visible in DescribeTasks) and in local `~/.seir/*.jwt` (mode 600). Short-lived, read-only, synthetic user. Delete `~/.seir/*.jwt` after the gate. | student | accepted for lab |
| F9 | Info | B3 design | shared service token, no mTLS | B1 review note | per-caller service identity / mTLS in later gates | lab | open |
| F10 | Info (expiry) | B3 TLS secret | certificate validity | [`p04-b3-05`](../../project04_gate_b3/evidence/p04-b3-05-tls-secret-created.png) | 7-day classroom certs expire 2026-12-28; rotate or delete the stack before then | student | scheduled |

Stop conditions checked: no bypass, no unexpected authorization, no direct MCP access, no exposed token in logs, certificates valid. The ledger was not modified (read-only role).

## Declarations

- [x] No real customer/account data or financial ledger writes used.
- [x] No secrets, tokens, private keys or account balances included in submitted evidence.
- [x] OPA CLI, live IdP integration, AWS network and TLS results separately distinguished from local mocks.
- Reviewer approval / date: _(human signature required)_
