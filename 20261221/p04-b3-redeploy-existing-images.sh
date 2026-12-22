#!/usr/bin/env bash
# Project 04 Gate B3 redeploy after the first attempt rolled back
# (ECS rejected ContainerName/ContainerPort on A-record service registries; fixed in infra/b3.yaml).
# Same CloudFormation deploy as scripts/deploy.sh, but reuses the images already pushed
# (ECR repos exist and carry the deny-delete policy, so deploy.sh's "repo exists" check would refuse).
# Run from project04_gate_b3 with the B3 env vars exported (AWS_REGION, CONFIRM_ACCOUNT_ID, MCP_*).
set -euo pipefail
: "${AWS_REGION:?}" "${CONFIRM_ACCOUNT_ID:?}" "${MCP_ISSUER:?}" "${MCP_AUDIENCE:?}" "${MCP_JWKS_URL:?}"
[[ -f infra/b3.yaml ]] || { echo 'Run from project04_gate_b3' >&2; exit 2; }
actual=$(aws sts get-caller-identity --query Account --output text)
[[ "$actual" == "$CONFIRM_ACCOUNT_ID" ]] || { echo 'AWS account mismatch' >&2; exit 2; }
BASE_STACK=seir-m3-lab03-gate02; A4_STACK=seir-m3-project04-a4; B3_STACK=seir-m3-project04-b3
B3_TLS_SECRET_NAME=${B3_TLS_SECRET_NAME:-seir/m3/project04/b3/classroom-tls}

status=$(aws cloudformation describe-stacks --region "$AWS_REGION" --stack-name "$B3_STACK" --query 'Stacks[0].StackStatus' --output text 2>/dev/null || echo NONE)
echo "== Existing B3 stack status: $status"
if [[ "$status" == ROLLBACK_COMPLETE ]]; then
  echo "== Deleting the rolled-back (empty) B3 stack"
  aws cloudformation delete-stack --region "$AWS_REGION" --stack-name "$B3_STACK"
  aws cloudformation wait stack-delete-complete --region "$AWS_REGION" --stack-name "$B3_STACK"
elif [[ "$status" == CREATE_COMPLETE || "$status" == UPDATE_COMPLETE ]]; then
  echo "== Stack exists ($status): this run is a stack UPDATE"
elif [[ "$status" != NONE ]]; then
  echo "B3 stack is $status; inspect before continuing" >&2; exit 2
fi

output(){ aws cloudformation describe-stacks --region "$AWS_REGION" --stack-name "$1" --query "Stacks[0].Outputs[?OutputKey=='$2'].OutputValue|[0]" --output text; }
resource(){ aws cloudformation describe-stack-resource --region "$AWS_REGION" --stack-name "$1" --logical-resource-id "$2" --query StackResourceDetail.PhysicalResourceId --output text; }
VPC_ID=$(resource "$BASE_STACK" Vpc)
SUB_A=$(output "$A4_STACK" PrivateSubnetA); SUB_B=$(output "$A4_STACK" PrivateSubnetB)
CLUSTER=$(output "$A4_STACK" ClusterArn)
DB_ID=$(resource "$BASE_STACK" Database)
DB_HOST=$(aws rds describe-db-instances --region "$AWS_REGION" --db-instance-identifier "$DB_ID" --query 'DBInstances[0].Endpoint.Address' --output text)
DB_SG=$(resource "$BASE_STACK" DatabaseSecurityGroup)
READER=$(resource "$A4_STACK" ReaderSecret); TOKEN=$(resource "$A4_STACK" SharedToken); CURSOR=$(resource "$A4_STACK" CursorSecret)
TLS_ARN=$(aws secretsmanager describe-secret --region "$AWS_REGION" --secret-id "$B3_TLS_SECRET_NAME" --query ARN --output text)
reg="$actual.dkr.ecr.$AWS_REGION.amazonaws.com"
# Per-component tag (repos are IMMUTABLE, so a fixed image gets a new tag), e.g. OPA_TAG=b3-opafix
image(){ local repo="seir-m3-project04-b3-$1" tag="$2" sha; sha=$(aws ecr describe-images --region "$AWS_REGION" --repository-name "$repo" --image-ids imageTag="$tag" --query 'imageDetails[0].imageDigest' --output text); printf '%s/%s@%s' "$reg" "$repo" "$sha"; }
GW=$(image gateway "${GATEWAY_TAG:-b3}"); BK=$(image bank "${BANK_TAG:-b3}"); OPA=$(image opa "${OPA_TAG:-b3}")
printf '== Images (pinned by digest):\n   %s\n   %s\n   %s\n' "$GW" "$BK" "$OPA"

aws cloudformation validate-template --region "$AWS_REGION" --template-body file://infra/b3.yaml >/dev/null && echo "== Template valid"
aws cloudformation deploy --region "$AWS_REGION" --stack-name "$B3_STACK" --template-file infra/b3.yaml \
  --capabilities CAPABILITY_IAM --parameter-overrides \
  "VpcId=$VPC_ID" "PrivateSubnetA=$SUB_A" "PrivateSubnetB=$SUB_B" "ClusterArn=$CLUSTER" \
  "DatabaseEndpoint=$DB_HOST" "DatabaseSecurityGroupId=$DB_SG" \
  "ReaderSecretArn=$READER" "SharedTokenArn=$TOKEN" "CursorSecretArn=$CURSOR" "TlsSecretArn=$TLS_ARN" \
  "GatewayImage=$GW" "BankImage=$BK" "OpaImage=$OPA" \
  "McpIssuer=$MCP_ISSUER" "McpAudience=$MCP_AUDIENCE" "McpJwksUrl=$MCP_JWKS_URL"
echo 'B3 stack deployed. Next: verify services, then positive and negative tests.'
