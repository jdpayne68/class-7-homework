#!/usr/bin/env bash
# Project 04 Gate C4: wraps the lab's scripts/run_task.sh and prints the task's CloudWatch log.
# Usage (from project04_gate_c4, env vars from deploy step set): p04-c4-run.sh <step label> provision|migrate|start|inspect|resume [args]
# A step label starting with "EXPECT_FAIL" passes when the task exits non-zero (refusal tests).
set -uo pipefail
label=$1; shift
mode=$1
: "${AWS_REGION:?}" "${C4_STACK:?}"
export TASK_SG=${TASK_SG:-$(aws cloudformation describe-stacks --region "$AWS_REGION" --stack-name "$C4_STACK" --query "Stacks[0].Outputs[?OutputKey=='TaskSecurityGroup'].OutputValue|[0]" --output text)}
grp=$(aws cloudformation describe-stacks --region "$AWS_REGION" --stack-name "$C4_STACK" --query "Stacks[0].Outputs[?OutputKey=='LogGroup'].OutputValue|[0]" --output text)
echo "== $label"
out=$(bash scripts/run_task.sh "$@" 2>&1); rc=$?
arn=$(sed -n 's/^Task: //p' <<<"$out"); code=$(sed -n 's/^Exit code: //p' <<<"$out")
echo "   task: ${arn##*/}  exit: ${code:-?}"
[[ -n "$arn" ]] || { echo "$out"; exit 1; }
prefix=incident; [[ "$mode" == provision ]] && prefix=provision
sleep 3
aws logs get-log-events --region "$AWS_REGION" --log-group-name "$grp" --log-stream-name "$prefix/incident/${arn##*/}" \
  --start-from-head --query 'events[].message' --output text 2>/dev/null | tr '\t' '\n' | python3 "$(dirname "$0")/tools/p04_c4_log_summary.py"
if [[ "$label" == EXPECT_FAIL* ]]; then [[ "$rc" != 0 ]] && echo "   PASS (refused as expected)" || { echo "   FAIL (was not refused)"; exit 1; }
else [[ "$rc" == 0 ]] || exit 1; fi
