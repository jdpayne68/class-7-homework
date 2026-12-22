# SEIR Foundations - Module 3 - Lab 03 - Gate 02 Submission

Private Amazon RDS PostgreSQL + ECS/Fargate: persistent synthetic ledger

- Student: Jacques Payne
- Date: 2026-12-20
- Region: us-east-1
- Stack: `seir-m3-lab03-gate02`

## Deliverables -> evidence

| # | Deliverable | Result | Evidence |
|---|---|---|---|
| 1 | AWS identity and region | IAM user JPAdmin, us-east-1, ALB allowlist = my public IP /32 | [`lab3-gate02-00-identity-cidr-template-valid.png`](lab3-gate02-00-identity-cidr-template-valid.png), [`lab3-gate02-01-unit-tests-15-ok.png`](lab3-gate02-01-unit-tests-15-ok.png) |
| 2 | ECR immutable digest + stack resources | `seir-m3-lab03-gate02@sha256:0961bdac42803dc0c8775055c7d3664f07fbe1ce3478885a817e7ece6ee9b2e8` (tag `gate02-20261220220435`, linux/amd64); 34 resources CREATE_COMPLETE | [`lab3-gate02-02-image-push-digest.png`](lab3-gate02-02-image-push-digest.png), [`lab3-gate02-03-stack-create-complete.png`](lab3-gate02-03-stack-create-complete.png), [`lab3-gate02-07-stack-resources-all-complete.png`](lab3-gate02-07-stack-resources-all-complete.png) |
| 3 | RDS private and encrypted | `available`, PubliclyAccessible=False, StorageEncrypted=True, postgres 16.16, db.t3.micro, MultiAZ False, in private subnets subnet-01a1d56de1aac1513 / subnet-0ffc3e946a338876c, KMS key aws/rds | [`lab3-gate02-06-verify-aws-pass.png`](lab3-gate02-06-verify-aws-pass.png), [`lab3-gate02-10-rds-private-encrypted-private-subnets.png`](lab3-gate02-10-rds-private-encrypted-private-subnets.png), [`lab3-gate02-console-04`](lab3-gate02-console-04-rds-available-db-t3-micro.png), `-console-11` |
| 4 | DB SG accepts only ECS task SG on 5432 | DB SG `sg-0f6b6ee8c50b91d7b`: one rule, tcp 5432 from task SG `sg-0457f9acb3951dee0`, 0 CIDR ranges | [`lab3-gate02-08-db-sg-5432-from-task-sg-only.png`](lab3-gate02-08-db-sg-5432-from-task-sg-only.png) |
| 5 | Migration task STOPPED, exit 0, `SCHEMA_MIGRATION_OK` | Task `da72260d4571441db8acf8c2449ea477`: STOPPED, exitCode 0, EssentialContainerExited, command `python -m app.migrate`, log `SCHEMA_MIGRATION_OK` | [`lab3-gate02-04-migration-exit-0.png`](lab3-gate02-04-migration-exit-0.png), [`lab3-gate02-05-migration-task-stopped-exit0-log.png`](lab3-gate02-05-migration-task-stopped-exit0-log.png) |
| 6 | ECS desired/running 2, two healthy targets | desired 2 / running 2 / pending 0; targets 10.83.10.119 and 10.83.11.115 healthy | [`lab3-gate02-06-verify-aws-pass.png`](lab3-gate02-06-verify-aws-pass.png) |
| 7 | Transfer, replay, conservation, persistence | $1.25 transfer `7a0f796c-f224-4dd1-ba04-099492b160c7` -> 998.75 / 501.25 (sum 1500.00); replay did not double-post; balances unchanged after task replacement | [`lab3-gate02-06-verify-aws-pass.png`](lab3-gate02-06-verify-aws-pass.png), [`lab3-gate02-09-persistence-task-replaced-balances-unchanged.png`](lab3-gate02-09-persistence-task-replaced-balances-unchanged.png) |
| 8 | Cleanup | _pending - see Cleanup section_ | _pending_ |

## Persistence exercise (22:20:22Z - 22:21:50Z)

| | Value |
|---|---|
| RDS instance (unchanged throughout) | `seir-m3-lab03-gate02-database-tp2cvhpauv2d`, status available |
| Balances before | 1001 = 998.75, 1002 = 501.25, sum 1500.00 |
| Task stopped | `...1be68377d4014fe4b94346dce9c9a767` |
| Task retained | `...84a2e624d6254bc39e7f1805e6b69836` |
| Replacement task | `...1183247621ab48b2a7ed932d33140189` |
| Targets after | 10.83.11.115 healthy, 10.83.10.50 healthy (new), 10.83.10.119 draining (stopped task leaving) |
| Balances after | 1001 = 998.75, 1002 = 501.25, sum 1500.00 (unchanged) |

ECS replaced the stopped task and returned to 2 healthy targets in about 90 seconds. No transfer was posted during the exercise, so balances must match, and they do.

## Why task replacement does not destroy the RDS data (draft - reword in your own words)

The ECS tasks are stateless compute. Each task is a container started from the same immutable image digest; it holds no ledger data on its own disk. Every balance, transfer and journal entry is written to the RDS PostgreSQL instance, which is a separate resource with its own encrypted EBS-backed storage in the private subnets. When I stopped one task, ECS service reconciliation saw running (1) < desired (2) and launched a replacement from the same task definition. The new task received the same DB endpoint and the same Secrets Manager credentials through the execution role, connected to the same database, and read the same rows. The database was never stopped, replaced or modified, so its data survived. This is the difference from Gate 01: there, `docker compose down -v` deleted the Postgres volume and the data with it. In Gate 02, the only thing that would destroy the ledger is deleting the RDS instance itself, which happens when the CloudFormation stack is deleted (DeletionPolicy Delete, 0 backup retention, no final snapshot).

## Notes / lab compromises (from the runbook)

- HTTP only, allowlisted to one /32; not encrypted in transit at the ALB.
- Single NAT gateway (AZ dependency), Single-AZ RDS, master DB user, non-rotating secret: cost-motivated learning compromises.
- ALB readiness checks COBOL only (`/ready`); DB health is `/db/ready`.
- Secrets Manager password was never displayed.

## Cleanup

_Pending instructor decision: tear down now, or keep the stack for Project 04 Gate A4._ Per instructor instruction, cleanup deletes the CloudFormation stack only; the ECR repository `seir-m3-lab03-gate02` is retained (deny-delete repository policy applied) for future labs, so [`cleanup_aws.sh`](../code/scripts/cleanup_aws.sh) is not run as written.
