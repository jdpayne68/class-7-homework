# Project 04 Gate C4: Durable Incident Workflow on a Separate RDS Checkpoint

Student: Jacques Payne  Date: 2026-12-21  Account: 111122223333 (IAM user JPAdmin), us-east-1

## Definition of Done (measured in AWS)

| Item | Result | Evidence |
|---|---|---|
| IAM account and resource scope confirmed | PASS. `CONFIRM_ACCOUNT_ID=111122223333` guard in the lab scripts; deployed into the Lab03 VPC `vpc-0e9ffb1e558b12777`, private subnets `subnet-01a1d56de1aac1513` / `subnet-0ffc3e946a338876c`, Lab03 ECS cluster | [p04-c4-01-build-push-deploy-1..4.png](p04-c4-01-build-push-deploy-1.png) ([2](p04-c4-01-build-push-deploy-2.png), [3](p04-c4-01-build-push-deploy-3.png), [4](p04-c4-01-build-push-deploy-4.png)) |
| C4 stack deployed; checkpoint RDS private and encrypted | PASS. Stack `seir-m3-project04-c4` created (9m21s). DB `seir-m3-project04-c4-workflowdb-ggbztptkh619`: postgres 18.3, db.t3.micro, `PubliclyAccessible=false`, `StorageEncrypted=true`, single-AZ, 20 GB gp3, status `available` | [p04-c4-01-build-push-deploy-4.png](p04-c4-01-build-push-deploy-4.png), AWS read below |
| Provision exits 0; migrate prints CHECKPOINT_SCHEMA_READY | PASS. Task `74d2df1a…` exit 0 `WORKFLOW_ROLE_READY`; task `b2a35357…` exit 0 `{"status": "CHECKPOINT_SCHEMA_READY"}` | [p04-c4-02-ecs-8-tasks-lifecycle.png](p04-c4-02-ecs-8-tasks-lifecycle.png) |
| Start stops 0 with AWAITING_REVIEW; inspect (different ARN) reads same thread | PASS. Start `25be29e5…`: AWAITING_REVIEW, pending `['human_review']`, 4 findings, HIGH. Inspect `dfe0c61e…`: identical state | same |
| Resume stops 0 with REJECTED and `actions_executed=[]` | PASS. Task `ef80e911…`: REJECTED, `decision_approved=False`, reviewer `instructor`, `actions_executed=[]` | same |
| Terminal resume and duplicate start rejected | PASS. Duplicate start `5181f904…` exit 1 `incident already exists; no replay of analysis`. Terminal resume `dcd42276…` exit 1 `terminal case cannot resume`. Final inspect `0600617f…` still REJECTED | same |
| Task SG cannot reach banking RDS; runtime task has no master secret | PASS (see network section) | AWS read below |
| Live CrewAI/MCP/OPA integration | NOT CLAIMED. The README says this is out of scope for C4. CrewAI was demonstrated separately in C2 (Bedrock Haiku 4.5 and Sonnet 4.6); C4 ran `--mode deterministic` | [p04-c2-SUBMISSION.md](../../project04_gate_c2/evidence/p04-c2-SUBMISSION.md) |

**Incident UUID:** `eb5e6a8c-e025-4515-90be-24130246a9e7` (synthetic fixture). It was started exactly once; no checkpoints were deleted.

**Distinct ECS task IDs (8):** 74d2df1a7e0f4b3d8c1b07bc8fd42669, b2a35357fb8c4d16bdfc19de8d86d5df, 25be29e5e6e248e6bac8c53bf78cff6d, dfe0c61ef9754145a7e54ae03c66fad0, 5181f9045bd94b5bbced399491dd765d, ef80e9110e264e508144d4a01ff0c879, dcd42276f23045c3981e8ae4f627485e, 0600617fbe7f4989ae866886e8007c95

**Checkpoint state before resume:** AWAITING_REVIEW, next node `human_review`, decision null.
**After resume:** REJECTED, next nodes empty, decision `approved=false`, reviewer `instructor`, rationale "Need independent evidence".

## Image

`111122223333.dkr.ecr.us-east-1.amazonaws.com/seir-m3-project04-c4@sha256:4f9146b18afcb48d06dc9998e037d7d3a69c6025c521994508392a653fd24843`. The task definitions pin the digest. The repo is IMMUTABLE and has the same deny-delete policy (`ProtectForFutureLabs`: Deny `ecr:DeleteRepository`, `ecr:BatchDeleteImage`) as the other lab repos, per Theo's "retain the ECR" rule.

## Network and secret isolation (read from AWS after the run)

- **Task SG** `sg-00f13ebd0f80c6765`: no inbound rules. Outbound: 5432 only to the C4 DbSG `sg-06e8d2df2a49e3c88`, plus 443.
- **C4 DbSG** `sg-06e8d2df2a49e3c88`: inbound 5432 only from the Task SG.
- **Banking RDS SG** `sg-0f6b6ee8c50b91d7b` (Lab03 database): inbound 5432 only from `sg-0457f9acb3951dee0`, `sg-0d362cedc48d042e3` and `sg-0c0c0daf7654a8c44` (B3 BankSG). The C4 Task SG is not on the list. The Task SG also has no egress to it. The path is blocked at both ends.
- **IncidentTask secrets:** `CHECKPOINT_PASSWORD` only (workflow_app role). **ProvisionTask secrets:** `CHECKPOINT_PASSWORD` and `CHECKPOINT_MASTER_PASSWORD`. They use separate execution roles, so only the provision role can read the RDS master secret. Both containers run with `readonlyRootFilesystem=true`.
- **CloudWatch** log group `seir-m3-project04-c4-LogGroup-WE9oy3aCB1cL`: filter for `password / PASSWORD / BEGIN / secret` over the run window returned **0 events**.
- No secret values were displayed or retrieved at any point.

## Changes I made before deploying (carried forward from C2/C3)

C4 shipped with the original, unfixed C2 contracts and C3 graph. I copied my fixes in and added tests:

| ID | File | Fix |
|---|---|---|
| H1-H3 (from C2) | common/schemas/contracts.py | Report re-validated through strict JSON; all 4 specialists required; `event_type` pattern blocks instruction text |
| L1-L5 (from C2) | crews/live.py | Lax draft model for the LLM; code computes severity, review flag, timestamp and engine |
| H4 (from C3) | workflows/graph.py | An invalid resume decision re-prompts instead of permanently locking the case |
| H5 (from C3) | workflows/graph.py | Graph refuses to restart an existing case (defense in depth behind pg_cli's check) |
| H6 (from C3) | workflows/graph.py | Any HIGH/CRITICAL evidence goes to human review even if the model rates it LOW |
| tests | tests/test_contracts.py, tests/test_graph_hardening.py | Local run: 42 passed |

**Local rehearsal before AWS:** I ran the same image against a local Postgres 18 container with SSL. provision, migrate, start, inspect, duplicate start, reject and terminal resume all behaved as they did later in AWS. The 4 checkpoint tables are owned by `workflow_app`, which is not a superuser and has no CREATEROLE or CREATEDB. The container was removed afterwards.

## Limitations (honest scope)

1. **Reviewer is an asserted label.** `--reviewer instructor` is not bound to an identity. IAM RunTask permission is the only admission control. Gate D should bind the approval to an Entra identity (on-behalf-of token), as recommended in C1.
2. **The advisory lock is cooperative.** It serializes CLI writers only. Anything with the workflow_app password could write checkpoints directly.
3. **Checkpoints are operational state, not an audit log.** Immutable evidence (S3 Object Lock) belongs in Gate D.
4. **Task SG egress 443 to 0.0.0.0/0** is needed for ECR, Logs and Secrets Manager without VPC endpoints. Tighter option: interface endpoints plus a prefix-list egress.
5. **RunTask on ProvisionTask should be instructor-only.** My lab account has a single admin user, so this separation is noted, not enforced.

## Cost and teardown

The workflow DB costs about $0.55/day (db.t3.micro + 20 GB gp3 + 2 secrets). Each one-off Fargate task cost a fraction of a cent. The stack has `DeletionPolicy: Snapshot` on the DB, and the lab provides no destroy script ("requires deliberate instructor review"). Teardown when approved: delete the stack only, keep the ECR repo, and decide whether to keep or delete the final snapshot.
