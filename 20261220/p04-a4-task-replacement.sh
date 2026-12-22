#!/usr/bin/env bash
# Project 04 Gate A4, criterion 9: task replacement leaves RDS balances unchanged
# and the DB reader role still read-only.
# 1) read balances via Lab03 ALB, 2) record A4 task IDs, 3) stop the Bank and MCP tasks,
# 4) wait for ECS to replace them, 5) re-run verify.sh (least-privilege + private smoke),
# 6) re-read balances. Run from project04_gate_a4 with the A4 env vars exported.
set -euo pipefail
R=us-east-1
cfo() { aws cloudformation describe-stacks --region $R --stack-name "$1" --query "Stacks[0].Outputs[?OutputKey=='$2'].OutputValue" --output text; }
EP=$(cfo seir-m3-lab03-gate02 Endpoint)
C=$(cfo seir-m3-project04-a4 ClusterArn)
MCP=$(cfo seir-m3-project04-a4 McpServiceName); BANK=$(cfo seir-m3-project04-a4 BankServiceName)
bal() { for a in 1001 1002; do curl -fsS "$EP/v1/accounts/$a" | python3 -c 'import sys,json;d=json.load(sys.stdin);print(" ",d["account_id"],d["balance"])'; done; }
task() { aws ecs list-tasks --region $R --cluster "$C" --service-name "$1" --desired-status RUNNING --query 'taskArns[0]' --output text | awk -F/ '{print $NF}'; }

echo "== $(date -u +%FT%TZ) BEFORE balances"; bal | tee /tmp/p04-before.txt
OLD_MCP=$(task "$MCP"); OLD_BANK=$(task "$BANK")
echo "== Old tasks: mcp=$OLD_MCP bank=$OLD_BANK"
aws ecs stop-task --region $R --cluster "$C" --task "$OLD_MCP"  --reason "A4 criterion 9 replacement" --query 'task.lastStatus' --output text
aws ecs stop-task --region $R --cluster "$C" --task "$OLD_BANK" --reason "A4 criterion 9 replacement" --query 'task.lastStatus' --output text
echo "== Waiting for ECS to replace both tasks..."
sleep 20
aws ecs wait services-stable --region $R --cluster "$C" --services "$MCP" "$BANK"
NEW_MCP=$(task "$MCP"); NEW_BANK=$(task "$BANK")
echo "== New tasks: mcp=$NEW_MCP bank=$NEW_BANK"
[[ "$NEW_MCP" != "$OLD_MCP" && "$NEW_BANK" != "$OLD_BANK" ]] || { echo "tasks were not replaced" >&2; exit 1; }
echo "== Re-running verify.sh on the new tasks"
bash scripts/verify.sh
echo "== $(date -u +%FT%TZ) AFTER balances"; bal | tee /tmp/p04-after.txt
diff -q /tmp/p04-before.txt /tmp/p04-after.txt >/dev/null && echo "A4_TASK_REPLACEMENT_OK balances unchanged" || { echo "BALANCES CHANGED" >&2; exit 1; }
