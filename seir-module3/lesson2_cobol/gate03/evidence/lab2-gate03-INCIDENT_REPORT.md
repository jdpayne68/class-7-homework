# Gate 03 Incident Report — ECS desired-state recovery exercise

> Evidence files referenced below are in `evidence/gate03-script-evidence/` (copied from
> `SEIR-Foundations/module3/lesson2_cobol/gate03/evidence/gate03/`) and the `lab2-gate03-*.png`
> screenshots in this folder. All times are UTC as recorded in the evidence JSON/CSV.

## 1. Identification

| Field | Value |
|---|---|
| Student name | Jacques Payne |
| Date of exercise (UTC) | 2026-12-20 |
| AWS region | us-east-1 |
| CloudFormation stack name | seir-lab02-cobol |
| ECS cluster / service | seir-lab02-cobol-Cluster-iIVtM6hSEZk3 / seir-lab02-cobol-Service-sBpZM53WqlSj |
| Instructor-approved window | yes (Gate 03 assigned as homework by the instructor) |

## 2. Baseline (before the controlled stop)

| Field | Value |
|---|---|
| Baseline evidence directory | `evidence/gate03/baseline-20261220T202143Z` |
| Baseline result | PASS |
| Desired / running / pending counts | 2 / 2 / 0 |
| ALB targets (total / healthy) | 2 / 2 |
| Task A ID suffix (last 12 chars) | 923be52c06c6 (10.72.11.82) |
| Task B ID suffix (last 12 chars) | 647434c3788e (10.72.10.113) |

Attached:
- [`lab2-gate03-01-baseline-pass.png`](lab2-gate03-01-baseline-pass.png): baseline script output.
- [`lab2-gate03-05-console-ecs-service-2of2.png`](lab2-gate03-05-console-ecs-service-2of2.png): ECS console, 2 running / 0 pending, 2/2 tasks.
- [`lab2-gate03-07-console-target-group-2-healthy.png`](lab2-gate03-07-console-target-group-2-healthy.png) and `-07b-...summary.png`: target group, 2 healthy, 0 unhealthy / initial / draining.

Note: the console screenshots were taken right after recovery (20:37–20:41 UTC), when the service was back at the same 2/2/0 state with two healthy targets. The baseline numbers above come from the baseline script's read-only output at 20:21:43 UTC.

## 3. Controlled failure injection

| Field | Value |
|---|---|
| Full ARN of the task you stopped | arn:aws:ecs:us-east-1:111122223333:task/seir-lab02-cobol-Cluster-iIVtM6hSEZk3/bf4832511ad54a18837e923be52c06c6 |
| UTC time `stop-task` was issued | 2026-12-20T20:23:24Z (ECS `stoppingAt` 20:23:25Z) |
| Stop reason recorded by the script | "SEIR Gate03 controlled desired-state recovery exercise" (stopCode `UserInitiated`) |
| Stop evidence file | [`evidence/gate03/stop-20261220T202324Z.json`](gate03-script-evidence/stop-20261220T202324Z.json) |

Screenshot: [`lab2-gate03-02-stop-one-and-recovery.png`](lab2-gate03-02-stop-one-and-recovery.png)

## 4. Observed recovery timeline

| Field | Value |
|---|---|
| Observe evidence directory | `evidence/gate03/observe-20261220T202327Z` |
| UTC time counts first dropped below 2 running / 2 healthy | running dropped to 1 at 20:23:29Z (first poll). Healthy targets stayed at 2 until 20:23:52Z and dropped to 1 at 20:24:04Z. |
| UTC time running returned to 2 | 20:24:38Z |
| UTC time ALB reported two healthy targets again | 20:24:38Z (new target registered 20:24:27Z) |
| Total polls / poll interval used | 7 polls / 10 s (default limit 48) |
| Any `initial` / `draining` target states seen? | `draining` yes, from 20:24:04Z to 20:24:38Z. `initial` was not caught by the 10 s polls; the new target went from registered to healthy between polls. |

[`timeline.csv`](gate03-script-evidence/observe-20261220T202327Z/timeline.csv):

```text
utc_timestamp,desired,running,pending,targets_total,targets_healthy,target_states
2026-12-20T20:23:29Z,2,1,0,2,2,healthy+healthy
2026-12-20T20:23:40Z,2,1,0,2,2,healthy+healthy
2026-12-20T20:23:52Z,2,1,0,2,2,healthy+healthy
2026-12-20T20:24:04Z,2,1,1,2,1,draining+healthy
2026-12-20T20:24:15Z,2,1,1,2,1,draining+healthy
2026-12-20T20:24:26Z,2,1,1,2,1,draining+healthy
2026-12-20T20:24:38Z,2,2,0,3,2,draining+healthy+healthy
```

ECS service events (from [`collect-20261220T202849Z/service-events.json`](gate03-script-evidence/collect-20261220T202849Z/service-events.json)), UTC:

```text
20:23:57  deregistered 1 targets in target-group seir-l-Targe-VE0A5LN9G7WG
20:23:57  has begun draining connections on 1 tasks
20:23:58  has started 1 tasks: (task fe202187b2b24522a580045b079abb79)   <- replacement launched
20:24:27  registered 1 targets in target-group seir-l-Targe-VE0A5LN9G7WG
20:24:35  has reached a steady state
```

## 5. Replacement proof

| Field | Value |
|---|---|
| Retained task ID suffix | 647434c3788e |
| Stopped task ID suffix | 923be52c06c6 |
| New (replacement) task ID suffix | 045b079abb79 (10.72.11.150, us-east-1b) |
| [`gate03_compare.sh`](../code/scripts/gate03_compare.sh) result | PASS ("exactly one task was replaced and one survived") |

Screenshots:
- [`lab2-gate03-03-compare-pass-and-collect.png`](lab2-gate03-03-compare-pass-and-collect.png)
- [`lab2-gate03-06-console-tasks-retained-new-stopped.png`](lab2-gate03-06-console-tasks-retained-new-stopped.png): the console lists all three tasks, the retained one, the new one, and the stopped one.

## 6. Post-recovery verification

Through the ALB at 2026-12-20 20:35:29 UTC ([`lab2-gate03-04-post-recovery-endpoints-http200.png`](lab2-gate03-04-post-recovery-endpoints-http200.png)):

- `GET /health`: HTTP 200 `{"status":"healthy"}`
- `GET /ready`: HTTP 200 `{"status":"ready"}`
- `GET /v1/info`: HTTP 200 `{"hostname":"ip-10-72-10-113.ec2.internal","version":"gate02"}`
- `POST /v1/interest` (1000.00 @ 5.00% × 2 years): HTTP 200 `{"interest":"100.00","total":"1100.00","currency":"USD","method":"simple"}`
- `POST /v1/loan-payment` (1200.00 @ 0.00% × 12 months): HTTP 200 `{"monthly_payment":"100.00","currency":"USD"}`
- `POST /v1/transfer/validate` (250.00 against 500.00): HTTP 200 `{"decision":"APPROVED","posted":false}`

The observe script's own smoke run at recovery (20:24:38Z+) returned the same six bodies.

## 7. Local readiness-contract demonstration (Step 5)

| Field | Value |
|---|---|
| `/health` HTTP code with broken `COBOL_BIN` | 200 |
| `/ready` HTTP code with broken `COBOL_BIN` | 503 |

Screenshot: [`lab2-gate03-08-local-readiness-pass.png`](lab2-gate03-08-local-readiness-pass.png)

An ALB target group that health-checks `/ready` would mark this container **unhealthy** and stop sending it traffic, because `/ready` actually runs the COBOL binary and returns 503 when it can't. If the check used `/health`, the target would show healthy, because the web process is up. The ALB would then keep routing customers to a task where every interest, loan and transfer request fails.

## 8. Engineering explanation

When I stopped one task, ECS saw the service's running count drop from 2 to 1 within about 5 seconds, while the desired count was still 2. Because an ECS service is a desired-state controller, it launched a replacement task (`…045b079abb79`) at 20:23:58 to close that gap. I didn't change anything myself. The two views disagreed for about 30 seconds: ECS already reported running=1 at 20:23:29, but the ALB still listed both targets as healthy until 20:23:52. The ALB only moved the stopped task to `draining` once ECS deregistered it at 20:23:57. The new task was registered at 20:24:27, passed the `/ready` health check, and by 20:24:38 the service was back to running=2 with 2 healthy targets, about 74 seconds after the stop. The service events explained *why* each step happened (deregister, drain, start 1 task, register, steady state). The stopped task's `stopCode` (`UserInitiated`) and reason showed the cause was my controlled stop, not a crash or a bad deployment. CloudWatch logs showed the ALB's `/ready` health checks and the JSON request logs returning 200 on the surviving and new tasks. So running count, target health, and a working API are three separate signals, and recovery should only be called complete when all three agree, as [`gate03_compare.sh`](../code/scripts/gate03_compare.sh) and the post-recovery smoke test did. It also means the health check endpoint has to test the real dependency: `/ready` checks COBOL, so a task that is alive but broken gets pulled from rotation instead of serving failed transactions.

## 9. Cleanup

| Field | Value |
|---|---|
| Cleanup performed (UTC time) | stack delete started 20:48:52Z, `DELETE_COMPLETE` 20:57:30Z |
| `ACK_DELETE=yes bash scripts/cleanup.sh` output attached | no. By instructor instruction I deleted only the CloudFormation stack (`aws cloudformation delete-stack` + `wait stack-delete-complete`), because [`cleanup.sh`](../code/scripts/cleanup.sh) also deletes the ECR repository. Output: [`lab2-gate03-09-cleanup-stack-deleted-ecr-kept.png`](lab2-gate03-09-cleanup-stack-deleted-ecr-kept.png) |
| Console check: no stack / ALB / NAT / EIP / ECS service / ECR repo remains | Stack, ALB, NAT gateway, EIP, target group, ECS cluster/service and lab VPC: all gone (verified by CLI ~21:00 UTC and in the console ~21:13–21:16 UTC: [`lab2-cleanup-01`](../../cleanup/evidence/lab2-cleanup-01-console-cloudformation-no-stacks.png) CloudFormation 0 stacks, `-02` no load balancers, `-03` NAT gateway `nat-0f06fc58c5c1a11c6` **Deleted** 20:56:01 UTC, `-04` no Elastic IPs, `-05` ECR repos still present). ECR repositories `seir-lab02-cobol` and `seir-cobol-finance` intentionally **kept**. |
| If the environment was intentionally kept: instructor approval reference | Instructor (Theo): "keep the ECR and just turn it off". The ECR repos are retained for future labs and protected by a deny-delete repository policy. |
