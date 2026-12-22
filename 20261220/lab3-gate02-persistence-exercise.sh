#!/usr/bin/env bash
# Lab 03 Gate 02 - persistence exercise (student_readme_gate02.md, "Persistence exercise").
# 1) record balances + sum, 2) record service task ARNs + RDS id, 3) stop ONE task,
# 4) wait for ECS to replace it and 2 healthy targets, 5) re-read balances (must be unchanged).
set -euo pipefail
R=us-east-1; S=seir-m3-lab03-gate02
out() { aws cloudformation describe-stacks --stack-name $S --region $R --query "Stacks[0].Outputs[?OutputKey=='$1'].OutputValue | [0]" --output text; }
EP=$(out Endpoint); C=$(out ClusterName); SV=$(out ServiceName); TG=$(out TargetGroupArn); DB=$(out DatabaseId)
bal() { for a in 1001 1002; do curl -fsS "$EP/v1/accounts/$a" | python3 -c 'import sys,json;d=json.load(sys.stdin);print(d["account_id"],d["balance"])'; done; }
sum() { bal | awk '{s+=$2} END {printf "SUM %.2f\n", s}'; }
tasks() { aws ecs list-tasks --cluster $C --service-name $SV --desired-status RUNNING --region $R --query 'taskArns' --output text | tr '\t' '\n' | sort; }

echo "=== BEFORE  $(date -u +%H:%M:%SZ)"; bal; sum
echo "RDS instance: $DB"
BEFORE=$(tasks); echo "Service tasks:"; echo "$BEFORE"
VICTIM=$(echo "$BEFORE" | head -1)
echo; echo "=== Stopping ONE task: $VICTIM"
aws ecs stop-task --cluster $C --task "$VICTIM" --reason "SEIR Lab03 Gate02 persistence exercise" --region $R --query 'task.lastStatus' --output text
echo "Waiting for ECS to replace it and reach steady state (2-4 min)..."
sleep 20
aws ecs wait services-stable --cluster $C --services $SV --region $R
until [ "$(aws elbv2 describe-target-health --target-group-arn $TG --region $R --query 'length(TargetHealthDescriptions[?TargetHealth.State==`healthy`])' --output text)" = 2 ]; do sleep 10; done
echo; echo "=== AFTER  $(date -u +%H:%M:%SZ)"
AFTER=$(tasks); echo "Service tasks:"; echo "$AFTER"
echo "Targets:"; aws elbv2 describe-target-health --target-group-arn $TG --region $R --query 'TargetHealthDescriptions[*].[Target.Id,TargetHealth.State]' --output text
echo "RDS instance (same, untouched): $DB  status=$(aws rds describe-db-instances --db-instance-identifier $DB --region $R --query 'DBInstances[0].DBInstanceStatus' --output text)"
bal; sum
echo; echo "Retained : $(comm -12 <(echo "$BEFORE") <(echo "$AFTER") | sed 's#.*/#...#')"
echo "Stopped  : ${VICTIM##*/}"
echo "New      : $(comm -13 <(echo "$BEFORE") <(echo "$AFTER") | sed 's#.*/#...#')"
