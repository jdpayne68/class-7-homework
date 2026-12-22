# Project 04 Gate B3 - Private ECS Identity Enforcement, OPA and TLS (submission)

**Student:** Jacques Payne
**Date:** 2026-12-21 (UTC 2026-12-22)
**Account / Region:** 111122223333 / us-east-1
**Stack:** `seir-m3-project04-b3` (UPDATE_COMPLETE), in the Lab03 cluster beside `seir-m3-lab03-gate02` and `seir-m3-project04-a4`
**Identity provider:** Microsoft Entra ID (Class 7.5 tenant, Entra ID Free), configured with Terraform
**Data:** synthetic only

## Architecture as deployed

```text
B3 client task (ClientSG) --HTTPS, lab CA, Entra bearer token--> mcp-auth.seir-b3.internal:8000
  Gateway task (GatewaySG): JWT proxy :8000 -> OPA 127.0.0.1:8181 (policy) -> MCP server 127.0.0.1:8001
        --HTTPS, pinned CA + separate service token--> bank.seir-b3.internal:8765
  Bank task (BankSG): FastAPI TLS -> RDS as SELECT-only seir_bank_reader
```

## Identity provider: Entra ID via Terraform

- Terraform in `class7/20261221/entra-b3/` (azuread provider 3.10.0), remote state in S3 `terraform-state-jdpayne` key `seir-project04/b3-entra/terraform.tfstate` with S3 native locking. Apply: 13 added ([`p04-b3-02`](p04-b3-02-entra-terraform-apply-13-added.png)), state migration + no-drift plan ([`p04-b3-03`](p04-b3-03-entra-state-migrated-to-s3.png)).
- API app `seir-p04-b3-mcp-api`: v2 access tokens, scope `banking:read`, app roles `ledger_observer`, `fraud_investigator`, `account.1001`, `account.1002`, assignment required. Public test client `seir-p04-b3-test-client` (device code) with admin consent.
- Test user `chewbacca@communitah.info` assigned `fraud_investigator` + `account.1001` (account 1002 deliberately not granted).
- Values: `MCP_ISSUER=https://login.microsoftonline.com/00000000-.../v2.0`, `MCP_JWKS_URL=.../discovery/v2.0/keys`, `MCP_AUDIENCE=00000000-0000-0000-0000-000000000001`.
- Real token check ([`p04-b3-04`](p04-b3-04-entra-token-claims-verifier-pass.png)): RS256, `scp=banking:read`, `roles=[fraud_investigator, account.1001]`; B3 verifier against live Entra JWKS mapped `account_ids=[1001]`; wrong audience rejected.

## Deviations from the lab package (all recorded with evidence)

| # | Change | Why | Evidence |
|---|---|---|---|
| D1 | [`b2/identity.py`](../code/b2/identity.py): read `scp` when `scope` is absent; derive `account_ids` from app roles matching `account.<n>` when no `account_ids` claim | Entra v2 tokens use `scp` and have no integer-list claim. README item 4 allows adapting mapping. OPA policy unchanged. 6 new tests (57 -> 63). | [`p04-b3-01`](p04-b3-01-entra-mapping-63-passed-diffstat.png) |
| D2 | [`infra/b3.yaml`](../code/infra/b3.yaml) ServiceRegistries: removed `ContainerName`/`ContainerPort` | Lab defect: ECS rejects them for A-record Cloud Map services; first deploy rolled back | [`p04-b3-06-*`](p04-b3-06-deploy-attempt1-1.png) ([2](p04-b3-06-deploy-attempt1-2.png), [3](p04-b3-06-deploy-attempt1-3.png), [4](p04-b3-06-deploy-attempt1-4.png), [5](p04-b3-06-deploy-attempt1-ROLLBACK.txt)), [`p04-b3-06-deploy-attempt1-ROLLBACK.txt`](p04-b3-06-deploy-attempt1-ROLLBACK.txt) |
| D3 | `Dockerfile.opa`: `--log-level=warn` -> `error` (image tag `b3-opafix`) | Lab defect: OPA 1.10.1 has no `warn`; essential OPA container exited and crash-looped the gateway task | [`p04-b3-08-opa-crashloop-finding.txt`](p04-b3-08-opa-crashloop-finding.txt), [`p04-b3-09`](p04-b3-09-opafix-local-run-push-stack-update.png) |
| D4 | [`b3/serve_proxy.py`](../code/b3/serve_proxy.py), [`b3/serve_bank_tls.py`](../code/b3/serve_bank_tls.py): `logging.basicConfig(level=INFO)` (tags `b3-logfix`) | Lab defect: proxy and bank INFO audit events were dropped (A4 entry points have this line) | [`p04-b3-12-audit-logging-finding.txt`](p04-b3-12-audit-logging-finding.txt), [`p04-b3-13-*`](p04-b3-13-logfix-build-update-positive-1.png) ([2](p04-b3-13-logfix-build-update-positive-2.png), [3](p04-b3-13-logfix-build-update-positive-3.png)) |
| D5 | Redeploy with [`p04-b3-redeploy-existing-images.sh`](../p04-b3-redeploy-existing-images.sh) instead of [`deploy.sh`](../code/scripts/deploy.sh) | [`deploy.sh`](../code/scripts/deploy.sh) refuses when ECR repos exist; repos are kept and deny-delete locked per instructor | script |
| D6 | Added positive test [`p04-b3-run-positive-smoke.sh`](../p04-b3-run-positive-smoke.sh) + [`tools/p04_b3_positive_client.py`](../tools/p04_b3_positive_client.py) | Lab ships only a negative smoke. Token is passed in the RunTask override (visible in DescribeTasks for that task); short-lived, read-only, synthetic user | [`p04-b3-11`](p04-b3-11-positive-smoke-entra-8-cases-ok.png), [`p04-b3-13-*`](p04-b3-13-logfix-build-update-positive-1.png) ([2](p04-b3-13-logfix-build-update-positive-2.png), [3](p04-b3-13-logfix-build-update-positive-3.png)) |
| D7 | `PyYAML` installed in the venv | Lab [`requirements.txt`](../code/requirements.txt) omits it; [`tests/test_b3_stack.py`](../code/tests/test_b3_stack.py) imports `yaml` | [`p04-b3-00a`](p04-b3-00a-pytest-missing-pyyaml.txt) |

## Definition of done (README)

| Item | Result | Evidence |
|---|---|---|
| Bank and Gateway services desired/running >= 1; no public IP, no ALB | Gateway `auth:4` 1/1, Bank `bank:3` 1/1; both assignPublicIp DISABLED, 0 load balancers | [`p04-b3-14`](p04-b3-14-a4-retired-verify-passed.png), live check 2026-12-22 |
| Only proxy 8000 reachable from ClientSG; MCP 8001 and OPA 8181 no ingress | GatewaySG inbound: only tcp 8000 from ClientSG. Only container port mapped: 8000. BankSG inbound: only 8765 from GatewaySG. No CIDR ingress anywhere. | live SG check |
| Both hops hostname-verified TLS; cert valid, rotated before expiry | Client -> proxy: negative smoke verified chain + hostname `mcp-auth.seir-b3.internal` ([`p04-b3-10`](p04-b3-10-negative-smoke-ok.png)); positive client used the lab CA. Gateway -> bank: `https://bank.seir-b3.internal:8765` 200 in gateway log. Certificates are 7-day classroom certs created 2026-12-21; **must be rotated or the stack deleted by 2026-12-28.** | [`p04-b3-05`](p04-b3-05-tls-secret-created.png), [`p04-b3-10`](p04-b3-10-negative-smoke-ok.png), [`p04-b3-11`](p04-b3-11-positive-smoke-entra-8-cases-ok.png) |
| Gateway has no DB credentials, no RDS network path | Gateway task secrets: BANK_READ_TOKEN, CA, its own TLS cert/key only. DB SG 5432 allows Lab03 AppSG, A4 BankSG, B3 BankSG; not GatewaySG. | live check |
| Bank uses SELECT-only DB identity | Reuses A4 `ReaderSecret` (`seir_bank_reader`), proven `READ_ROLE_LEAST_PRIVILEGE_OK` in A4 (2026-12-20 evidence) | [`p04-a4-03`](../../project04_gate_a4/evidence/p04-a4-03-cloudwatch-read-role-markers.png) |
| Real issuer JWT valid path succeeds; wrong audience, forged role, expired token, out-of-scope account fail | Entra token: summary + history for 1001 = 200, isError False. Account 1002 = 403 POLICY_DENY. Tampered signature = 401. Wrong audience rejected by the B3 verifier with the real Entra token ([`p04-b3-04`](p04-b3-04-entra-token-claims-verifier-pass.png)). Forged role and expired token: covered by unit tests (`test_role_spoof`, `test_expired`), **not run live**. | [`p04-b3-11`](p04-b3-11-positive-smoke-entra-8-cases-ok.png), `p04-b3-13-3`, [`p04-b3-04`](p04-b3-04-entra-token-claims-verifier-pass.png) |
| OPA outage gives deny/unavailable, never allow | Unit tests `test_opa_outage_fails_closed`, `test_opa_undefined_fails_closed` (503). Not induced live. The OPA crash loop also showed fail-closed design: OPA is an essential container, so the gateway cannot run without it. | tests, [`p04-b3-08`](p04-b3-08-opa-crashloop-finding.txt) |
| No user bearer token forwarded to the bank | Proxy forwards only content-type, accept, protocol version, correlation id ([`b2/proxy.py`](../code/b2/proxy.py)); unit test asserts no Authorization upstream. Bank auth uses the separate service token. | code + tests |
| A4 legacy MCP service has zero running tasks | [`retire_legacy_a4.sh`](../code/scripts/retire_legacy_a4.sh) then [`verify.sh`](../code/scripts/verify.sh): "Infrastructure and legacy retirement checks passed." A4 MCP 0/0. A4 stack now has intentional DesiredCount drift. | [`p04-b3-14`](p04-b3-14-a4-retired-verify-passed.png) |
| Audit logs include correlation IDs and omit secrets, tokens, bodies | 8/8 proxy audit lines (allow and deny, with reason codes). MCP -> bank IDs match (`b72850ae...`, `d13cf33c...`). Search for `eyJ`, `Bearer`, `PRIVATE`, `password` in gateway and bank logs: 0 hits. **Known gap:** the proxy's correlation id is not carried into the MCP tool layer (gateway/server.py starts a new id); same code in B4. | `p04-b3-13-3`, CloudWatch |

## Positive test result (final run, task `fddcda6f...`)

| Case | Status | Proxy audit |
|---|---|---|
| initialize | 200 | allow / OK `e2631b8b...` |
| tools/list (exactly 2 read tools) | 200 | allow / OK `361c9909...` |
| get_account_summary 1001 | 200, isError False | allow / OK `e8a3dc72...` |
| get_transaction_history 1001 | 200, isError False | allow / OK `9d69a4b9...` |
| get_account_summary 1002 (not granted) | 403 | deny / POLICY_DENY `26ea76c1...` |
| invented `transfer_funds` | 400 | deny / INVALID_INPUT `de4a891a...` |
| extra `sql` argument | 400 | deny / INVALID_INPUT `b9605989...` |
| tampered signature | 401 | deny / UNAUTHORIZED `5baa62fd...` |

## Resources and cost

- New: stack `seir-m3-project04-b3` (gateway 1 vCPU/2 GB, bank 0.5 vCPU/1 GB), Cloud Map `seir-b3.internal`, secret `seir/m3/project04/b3/classroom-tls`, ECR repos `seir-m3-project04-b3-gateway|bank|opa` (deny-delete locked). About +$1.80/day.
- A4 MCP scaled to 0 (about -$0.60/day). A4 bank adapter still running (README allows it).
- Entra objects (free): 2 app registrations, 2 service principals, 1 consent grant, 2 role assignments.

## Cleanup (when approved)

`ACK_B3_DELETE=yes bash scripts/cleanup.sh` deletes the B3 stack only and keeps ECR images and the TLS secret (safe, unlike A4's script). Entra objects: `terraform destroy` in `entra-b3/` only if no later gate needs them. The 7-day TLS certificate expires 2026-12-28.
