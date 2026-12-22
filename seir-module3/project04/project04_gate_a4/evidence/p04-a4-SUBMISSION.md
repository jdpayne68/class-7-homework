# Project 04 Gate A4 - Private MCP Gateway on ECS (submission)

**Student:** Jacques Payne
**Date:** 2026-12-20 (UTC 2026-12-21)
**Account / Region:** 111122223333 / us-east-1
**Stack:** `seir-m3-project04-a4` (CREATE_COMPLETE), added beside base stack `seir-m3-lab03-gate02`
**Data:** synthetic only

## Pre-deploy checks

| Check | Result | Evidence |
|---|---|---|
| A2 tests + MCP tool list | 10 passed; exactly 2 tools | [`p04-a2-01-pytest-10-passed.png`](../../project04_gate_a2/evidence/p04-a2-01-pytest-10-passed.png), [`p04-a2-02-mcp-client-2-tools-only.png`](../../project04_gate_a2/evidence/p04-a2-02-mcp-client-2-tools-only.png) |
| A3 tests (audit events) | 17 passed; still 2 tools | [`p04-a3-01-pytest-17-passed-2-tools.png`](../../project04_gate_a3/evidence/p04-a3-01-pytest-17-passed-2-tools.png) |
| A4 tests, script syntax, identity | 23 passed, SCRIPTS SYNTAX OK, JPAdmin | [`p04-a4-00-tests-23-passed-syntax-identity.png`](p04-a4-00-tests-23-passed-syntax-identity.png) |

## Acceptance criteria

| # | Criterion | Result | Evidence |
|---|---|---|---|
| 1 | Stack deploys without replacing Lab03; images pinned by digest | A4 services run in the existing Lab03 cluster `seir-m3-lab03-gate02-Cluster-YjtSA07tPSP0`. MCP image `seir-project04-mcp-a4@sha256:374ab4ff...cd39d`, bank image `seir-project04-bank-a4@sha256:8f5ab201...130ad`. Both ECR repos IMMUTABLE. | [`p04-a4-01-deploy-push-stack-complete.png`](p04-a4-01-deploy-push-stack-complete.png) |
| 2 | RDS stays private; BankSG is the only new 5432 ingress | DB SG 5432 allows only `sg-0457f9acb3951dee0` (Lab03 app) and `sg-0d362cedc48d042e3` (BankSG). No CIDRs. | [`p04-a4-07a-security-groups-sg-only-ingress.png`](p04-a4-07a-security-groups-sg-only-ingress.png) |
| 3 | Gateway 8000 only from SmokeSG; bank 8765 only from gateway SG | McpSG 8000 from SmokeSG `sg-0f920ee70aa868322`; BankSG 8765 from McpSG `sg-062205b1a537436c1`. SmokeSG has no inbound rules. No CIDRs anywhere. | [`p04-a4-07a-security-groups-sg-only-ingress.png`](p04-a4-07a-security-groups-sg-only-ingress.png) |
| 4 | No public ALB or public IP | Both services: assignPublicIp DISABLED, 0 load balancers. Reached only via Cloud Map `seir.internal` (`mcp.seir.internal:8000`, `bank-read.seir.internal:8765`). | [`p04-a4-07b-services-no-public-ip-no-lb.png`](p04-a4-07b-services-no-public-ip-no-lb.png) |
| 5 | Distinct IAM roles and secrets | MCP, Bank and Provision each have their own execution and task roles. MCP gets only `SharedToken`; Bank gets `SharedToken`, `CursorSecret`, `ReaderSecret`; only the one-off Provision task gets the Lab03 admin `DbSecret`. Note: by template design the Verify task reuses the Bank roles and the Smoke task reuses the MCP roles, each with the minimum secrets it needs. | Stack template [`infra/a4.yaml`](../code/infra/a4.yaml); task definitions `:1` |
| 6 | Reader role is SELECT-only | Provision task `982bed26...` exit 0 logged `READ_ROLE_PROVISIONED`; verify task `be26713e...` exit 0 logged `READ_ROLE_LEAST_PRIVILEGE_OK` | [`p04-a4-02-provision-verify-tasks-exit0.png`](p04-a4-02-provision-verify-tasks-exit0.png), [`p04-a4-03-cloudwatch-read-role-markers.png`](p04-a4-03-cloudwatch-read-role-markers.png) |
| 7 | MCP lists exactly 2 tools with successful responses | Smoke task `6e8cb5d4...` exit 0 logged `A4_PRIVATE_MCP_SMOKE_OK`. [`deployment/smoke_mcp.py`](../code/deployment/smoke_mcp.py) prints this only after asserting the tool set is exactly `{get_account_summary, get_transaction_history}` and both calls for account 1001 return without error. | [`p04-a4-04-verify-services-smoke-exit0.png`](p04-a4-04-verify-services-smoke-exit0.png) |
| 8 | Correlated logs, no secrets | correlation_id `22e55e58-d836-4256-a2f4-0993b987ff60` appears in gateway (`get_account_summary`, allow, 200) and bank (`http_read`, allow, 200, 66 ms). Records hold only ids, outcome, status and timing; no tokens, passwords or balances. Service logs 14-day retention, ops logs 7-day. | [`p04-a4-05-correlated-logs-gateway-bank.png`](p04-a4-05-correlated-logs-gateway-bank.png) |
| 9 | Task replacement leaves balances and role unchanged | Stopped MCP `f167f242...` -> new `7561821a...`; Bank `36f2be01...` -> new `424e14dd...`. Re-run verify `7e8d611e...` = `READ_ROLE_LEAST_PRIVILEGE_OK`, smoke `6ea36e03...` = `A4_PRIVATE_MCP_SMOKE_OK`. Balances 1001 = 998.75, 1002 = 501.25 before (02:30:23Z) and after (02:33:11Z). | [`p04-a4-06-task-replacement-balances-unchanged.png`](p04-a4-06-task-replacement-balances-unchanged.png), script [`../p04-a4-task-replacement.sh`](../p04-a4-task-replacement.sh) |
| 10 | Record outputs, task results, logs, failures | This file. No test failures during A4. | All files above |

## Stack outputs (recorded)

| Output | Value |
|---|---|
| ClusterArn | seir-m3-lab03-gate02-Cluster-YjtSA07tPSP0 |
| NamespaceName | seir.internal |
| McpServiceName | seir-m3-project04-a4-McpService-BnAcQAgiM57i |
| BankServiceName | seir-m3-project04-a4-BankService-STh0JRjFdgqX |
| McpSG / BankSG / SmokeSG | sg-062205b1a537436c1 / sg-0d362cedc48d042e3 / sg-0f920ee70aa868322 |
| PrivateSubnetA / B | subnet-01a1d56de1aac1513 / subnet-0ffc3e946a338876c |
| Task definitions | seir-project04-mcp-a4:1, seir-project04-bank-read-a4:1, seir-project04-read-role-provision-a4:1, seir-project04-read-role-verify-a4:1, seir-project04-mcp-smoke-a4:1 |
| Ops log group | seir-m3-project04-a4-OpsLogs-3pY3aFWH5Pq2 |

## Cleanup

Pending instructor direction. Both ECR repos (`seir-project04-mcp-a4`, `seir-project04-bank-a4`) carry a deny-delete repository policy because the instructor said to retain ECR for future labs. Cleanup, when approved, is a CloudFormation stack delete only; the provided [`scripts/cleanup.sh`](../code/scripts/cleanup.sh) is not used as written because it also deletes the ECR repos. The `seir_bank_reader` DB role remains in RDS by design.

## Reflection

_(Write 3-5 sentences in your own words: why the gateway has no public path, why the bank adapter uses a separate SELECT-only role instead of the Lab03 admin user, and what the correlation id lets you trace.)_
