#!/usr/bin/env bash
# Lab 1 failure-exercise helper: registers a seir-cobol-batch task definition
# pointing at seir-cobol-finance:<tag>, runs it once on Fargate, waits for it
# to stop, then prints the exit code, stop reasons and CloudWatch log lines.
#
# Usage: ./run-task.sh <image-tag> [public|private]
#   public  (default) = task gets a public IP, as deploy.sh does
#   private           = no public IP -> no route to ECR/CloudWatch (network failure)
set -uo pipefail
TAG=${1:?usage: ./run-task.sh <image-tag> [public|private]}
NET=${2:-public}
AWS_REGION=us-east-1
CLUSTER=seir-module3
FAMILY=seir-cobol-batch
LOGGROUP=/ecs/seir-cobol-batch
ACCOUNT=$(aws sts get-caller-identity --query Account --output text)
IMAGE="${ACCOUNT}.dkr.ecr.${AWS_REGION}.amazonaws.com/seir-cobol-finance:${TAG}"
VPC=$(aws ec2 describe-vpcs --filters Name=isDefault,Values=true --query 'Vpcs[0].VpcId' --output text --region "$AWS_REGION")
SUBNET=$(aws ec2 describe-subnets --filters "Name=vpc-id,Values=${VPC}" --query 'Subnets[0].SubnetId' --output text --region "$AWS_REGION")
SG=$(aws ec2 describe-security-groups --filters "Name=vpc-id,Values=${VPC}" Name=group-name,Values=seir-cobol-no-ingress --query 'SecurityGroups[0].GroupId' --output text --region "$AWS_REGION")
PUBIP=ENABLED; [[ "$NET" == private ]] && PUBIP=DISABLED

TD=$(mktemp)
cat > "$TD" <<JSON
{"family":"${FAMILY}","requiresCompatibilities":["FARGATE"],"networkMode":"awsvpc","cpu":"256","memory":"512","executionRoleArn":"arn:aws:iam::${ACCOUNT}:role/seir-ecs-task-execution-lab","runtimePlatform":{"cpuArchitecture":"X86_64","operatingSystemFamily":"LINUX"},"containerDefinitions":[{"name":"cobol","image":"${IMAGE}","essential":true,"readonlyRootFilesystem":true,"logConfiguration":{"logDriver":"awslogs","options":{"awslogs-group":"${LOGGROUP}","awslogs-region":"${AWS_REGION}","awslogs-stream-prefix":"ecs"}}}]}
JSON
REV=$(aws ecs register-task-definition --cli-input-json "file://${TD}" --query 'taskDefinition.revision' --output text --region "$AWS_REGION")
rm -f "$TD"

echo "Image:           ${IMAGE}"
echo "Task definition: ${FAMILY}:${REV}   public IP: ${PUBIP}"
TASK=$(aws ecs run-task --cluster "$CLUSTER" --launch-type FARGATE --task-definition "${FAMILY}:${REV}" --count 1 \
  --network-configuration "awsvpcConfiguration={subnets=[${SUBNET}],securityGroups=[${SG}],assignPublicIp=${PUBIP}}" \
  --query 'tasks[0].taskArn' --output text --region "$AWS_REGION")
echo "Task:            ${TASK}"
echo "Waiting for the task to stop (1-5 minutes)..."
aws ecs wait tasks-stopped --cluster "$CLUSTER" --tasks "$TASK" --region "$AWS_REGION"

echo "================ RESULT ================"
aws ecs describe-tasks --cluster "$CLUSTER" --tasks "$TASK" --region "$AWS_REGION" \
  --query 'tasks[0].{StopCode:stopCode,StoppedReason:stoppedReason,ExitCode:containers[0].exitCode,ContainerReason:containers[0].reason}' \
  --output yaml
echo "================ CLOUDWATCH LOGS ================"
TASKID=${TASK##*/}
LOGS=$(aws logs get-log-events --log-group-name "$LOGGROUP" --log-stream-name "ecs/cobol/${TASKID}" \
  --query 'events[].[message]' --output text --region "$AWS_REGION" 2>/dev/null)
if [[ -n "$LOGS" ]]; then echo "$LOGS"; else echo "(no log lines - the COBOL program never ran)"; fi
