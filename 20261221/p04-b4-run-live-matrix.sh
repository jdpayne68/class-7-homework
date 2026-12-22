#!/usr/bin/env bash
# Project 04 Gate B4 live adversarial matrix (README "required live instructor activities").
# Runs the B3 smoke task definition (gateway image, ClientSG, lab CA) with a command override that
# executes tools/p04_b4_live_client.py inside the VPC against https://mcp-auth.seir-b3.internal:8000/mcp,
# using Chewbacca's Entra token from ~/.seir/p04-b3-token.jwt (from p04-b3-entra-token-check.py).
# Note: the token travels in the ECS RunTask override, so it is visible in DescribeTasks for that task.
# It is a short-lived (~60-90 min), read-only, synthetic-user token; acceptable for this lab, not for production.
set -euo pipefail
: "${AWS_REGION:?}" "${CONFIRM_ACCOUNT_ID:?}" "${MCP_ISSUER:?}" "${MCP_AUDIENCE:?}" "${MCP_JWKS_URL:?}"
[[ "$(aws sts get-caller-identity --query Account --output text)" == "$CONFIRM_ACCOUNT_ID" ]] || { echo 'AWS account mismatch' >&2; exit 2; }
HERE=$(cd "$(dirname "$0")" && pwd)
TOK_FILE=~/.seir/p04-b3-token.jwt
[[ -s $TOK_FILE ]] || { echo "No token at $TOK_FILE; run p04-b3-entra-token-check.py first" >&2; exit 2; }
python3 - "$TOK_FILE" <<'PY' || { echo 'Token expired or expiring within 5 minutes; run p04-b3-entra-token-check.py again' >&2; exit 2; }
import base64,json,sys,time
p=open(sys.argv[1]).read().split('.')[1]; c=json.loads(base64.urlsafe_b64decode(p+'='*(-len(p)%4)))
left=c['exp']-time.time(); print(f'== Token valid for {int(left//60)} more minutes'); sys.exit(0 if left>300 else 1)
PY
B3_STACK=seir-m3-project04-b3; BASE=seir-m3-lab03-gate02
out(){ aws cloudformation describe-stacks --region "$AWS_REGION" --stack-name "$B3_STACK" --query "Stacks[0].Outputs[?OutputKey=='$1'].OutputValue|[0]" --output text; }
res(){ aws cloudformation describe-stack-resource --region "$AWS_REGION" --stack-name "$BASE" --logical-resource-id "$1" --query StackResourceDetail.PhysicalResourceId --output text; }
cluster=$(out ClusterArn); taskdef=$(out SmokeTaskArn); sg=$(out ClientSG)
sub_a=$(res PrivateSubnetA); sub_b=$(res PrivateSubnetB)
overrides=$(python3 - "$HERE/tools/p04_b4_live_client.py" "$TOK_FILE" <<'PY'
import json,sys
import os,zlib,base64; code="import zlib,base64;exec(zlib.decompress(base64.b64decode(%r)))" % base64.b64encode(zlib.compress(open(sys.argv[1],"rb").read(),9)).decode(); tok=open(sys.argv[2]).read().strip(); idp=os.path.expanduser("~/.seir/p04-b3-idtoken.jwt"); idt=open(idp).read().strip() if os.path.exists(idp) else ""
o={"containerOverrides":[{"name":"smoke","command":["python","-c",code],
      "environment":[{"name":"MCP_TOKEN","value":tok},{"name":"MCP_ID_TOKEN","value":idt}]+[{"name":k,"value":os.environ[k]} for k in ("MCP_ISSUER","MCP_AUDIENCE","MCP_JWKS_URL")]}]}
doc=json.dumps(o,separators=(",",":"))
sys.stderr.write("== RunTask overrides size: %d of 8192 bytes\n" % len(doc))
if len(doc) > 8192: sys.exit("Overrides too large for ECS")
print(doc)
PY
)
arn=$(aws ecs run-task --region "$AWS_REGION" --cluster "$cluster" --task-definition "$taskdef" --launch-type FARGATE \
  --network-configuration "awsvpcConfiguration={subnets=[$sub_a,$sub_b],securityGroups=[$sg],assignPublicIp=DISABLED}" \
  --overrides "$overrides" --query 'tasks[0].taskArn' --output text)
[[ -n "$arn" && "$arn" != None ]] || { echo 'RunTask failed' >&2; exit 2; }
tid=${arn##*/}; echo "== B4 live matrix task: $tid (waiting for it to finish)"
aws ecs wait tasks-stopped --region "$AWS_REGION" --cluster "$cluster" --tasks "$arn"
code=$(aws ecs describe-tasks --region "$AWS_REGION" --cluster "$cluster" --tasks "$arn" --query 'tasks[0].containers[0].exitCode' --output text)
grp=$(aws cloudformation describe-stack-resource --region "$AWS_REGION" --stack-name "$B3_STACK" --logical-resource-id GatewayLogs --query StackResourceDetail.PhysicalResourceId --output text)
echo "== exitCode=$code  logs ($grp, stream smoke/smoke/$tid):"
aws logs get-log-events --region "$AWS_REGION" --log-group-name "$grp" --log-stream-name "smoke/smoke/$tid" --start-from-head --query 'events[].message' --output text | tr '\t' '\n'
[[ "$code" == 0 ]] || exit 3
