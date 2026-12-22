#!/usr/bin/env bash
# Project 04 Gate D2 live: deploy tiny collector stack, emit signed + adversarial lines, collect with read-only role,
# collect real unsigned B3 logs, and prove the collector role cannot write or read outside its allowlist.
# Run from project04_gate_d2 with .venv active. Costs ~$0 (one log group, 7-day retention, two IAM roles).
set -uo pipefail
export AWS_REGION=us-east-1 AWS_DEFAULT_REGION=us-east-1
W=~/Documents/Documents-MacBook-Pro/TheoWAF/class7/20261221; CFG=$W/d2-config; OUT=evidence_output; mkdir -p $OUT
STACK=seir-m3-project04-d2; B3G=seir-m3-project04-b3-GatewayLogs-DgBlACyoo21J
[[ $(aws sts get-caller-identity --query Account --output text) == 111122223333 ]] || { echo "wrong account"; exit 1; }
out() { aws cloudformation describe-stacks --stack-name $STACK --query "Stacks[0].Outputs[?OutputKey=='$1'].OutputValue|[0]" --output text; }

echo "== 1 deploy $STACK (log group + write-only emitter role + read-only collector role)"
aws cloudformation deploy --stack-name $STACK --template-file $W/infra/p04-d2-collector.yaml --capabilities CAPABILITY_IAM \
  --parameter-overrides OperatorUserArn=arn:aws:iam::111122223333:user/JPAdmin B3GatewayLogGroupName=$B3G --no-fail-on-empty-changeset || exit 1
EMIT=$(out EmitterRoleArn); COLL=$(out CollectorRoleArn); echo "   emitter=${EMIT##*/} collector=${COLL##*/}"
sleep 10   # new IAM roles take a few seconds to become assumable

echo "== 2 signed emitter writes 8 lines (2 valid, 6 adversarial) to CloudWatch"
python $W/tools/p04_d2_emit.py "$EMIT" "$CFG" || exit 1
S=$(python -c "import json;print(json.load(open('$CFG/window.json'))['start_ms'])"); E=$(python -c "import json;print(json.load(open('$CFG/window.json'))['end_ms'])")
sleep 5

echo "== 3 assume read-only collector role"
eval "$(aws sts assume-role --role-arn "$COLL" --role-session-name d2-collector --query Credentials --output json | python -c '
import json,sys; c=json.load(sys.stdin)
print("export AWS_ACCESS_KEY_ID=%s AWS_SECRET_ACCESS_KEY=%s AWS_SESSION_TOKEN=%s" % (c["AccessKeyId"], c["SecretAccessKey"], c["SessionToken"]))')"
echo "   caller: $(aws sts get-caller-identity --query Arn --output text)"

echo "== 4 collect D2 group, strict mode (expect exit 2 because quarantine is non-empty)"
python -m collectors.cli --config $CFG/operator-trust.json --cloudwatch --start-ms $S --end-ms $E --output $OUT/d2-live-strict.json; echo "   exit=$?"
echo "== 5 collect D2 group with --allow-quarantine (expect 2 verified, 6 quarantined)"
python -m collectors.cli --config $CFG/operator-trust.json --cloudwatch --start-ms $S --end-ms $E --allow-quarantine --output $OUT/d2-live.json; echo "   exit=$?"
python $W/tools/p04_d2_summary.py $OUT/d2-live.json

echo "== 6 collect REAL unsigned B3 proxy audit logs from the B4 run (expect 0 verified, all quarantined)"
python -m collectors.cli --config $CFG/operator-trust-b3.json --cloudwatch --start-ms 1797905700000 --end-ms 1797906800000 --allow-quarantine --output $OUT/d2-b3-unsigned.json; echo "   exit=$?"
python $W/tools/p04_d2_summary.py $OUT/d2-b3-unsigned.json

echo "== 7 collector IAM scope (each should be AccessDenied)"
deny() { local r; r=$("$@" 2>&1); [[ "$r" == *AccessDenied* ]] && echo "   DENIED (good): ${*:2:2}" || echo "   NOT DENIED: ${*:2:2} -> ${r:0:150}"; }
deny aws logs put-log-events --log-group-name /aws/ecs/seir-d2/jwt --log-stream-name jwt/x --log-events timestamp=$(( $(date +%s) * 1000 )),message=forged
deny aws logs filter-log-events --log-group-name seir-m3-project04-c4-LogGroup-WE9oy3aCB1cL --limit 1
deny aws logs describe-log-groups --limit 1
deny aws s3 ls
deny aws logs delete-log-group --log-group-name /aws/ecs/seir-d2/jwt
unset AWS_ACCESS_KEY_ID AWS_SECRET_ACCESS_KEY AWS_SESSION_TOKEN

echo "== 8 output hygiene (raw message text must not appear in outputs)"
grep -l -E 'Original signed summary|mcp_auth_proxy|Pre-dated|eyJ|Bearer' $OUT/d2-live*.json $OUT/d2-b3-unsigned.json && echo "   LEAK" || echo "   no raw log bodies in outputs"
echo "D2_LIVE_DONE"
