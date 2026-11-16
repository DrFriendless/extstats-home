#!/usr/bin/env bash
# rds-tunnel.sh: scale the bastion ASG up, open an SSM port forward to RDS,
# and scale back down when the script exits
set -euo pipefail
set -a
source .env
set +a
export AWS="aws --region $AWS_REGION --profile drfriendless --output text --no-cli-pager"

ASG_NAME=$($AWS cloudformation describe-stacks \
  --stack-name "$STACK_NAME" \
  --query "Stacks[0].Outputs[?OutputKey=='BastionAsgName'].OutputValue" \
  --output text)

if [ -z "$ASG_NAME" ] || [ "$ASG_NAME" = "None" ]; then
  echo "Could not find BastionAsgName output on $STACK_NAME" >&2
  exit 1
fi

cleanup() {
  echo "Scaling bastion down..."
  $AWS autoscaling set-desired-capacity \
    --auto-scaling-group-name "$ASG_NAME" \
    --desired-capacity 0 >/dev/null
}
trap cleanup EXIT

echo "Scaling bastion up..."
$AWS autoscaling set-desired-capacity \
  --auto-scaling-group-name "$ASG_NAME" \
  --desired-capacity 1

echo "Waiting for the instance to come into service..."
INSTANCE_ID=""
until [ -n "$INSTANCE_ID" ] && [ "$INSTANCE_ID" != "None" ]; do
  INSTANCE_ID=$($AWS autoscaling describe-auto-scaling-groups \
    --auto-scaling-group-names "$ASG_NAME" \
    --query 'AutoScalingGroups[0].Instances[?LifecycleState==`InService`].InstanceId | [0]' \
    --output text)
  sleep 5
done

echo "Waiting for the SSM agent to register..."
until [ "$($AWS ssm describe-instance-information \
  --filters "Key=InstanceIds,Values=$INSTANCE_ID" \
  --query 'InstanceInformationList[0].PingStatus' \
  --output text 2>/dev/null)" = "Online" ]; do
  sleep 5
done

echo "Tunnel open on 127.0.0.1:$LOCAL_PORT. Press Ctrl+C to close and scale down."
$AWS ssm start-session \
  --target "$INSTANCE_ID" \
  --document-name AWS-StartPortForwardingSessionToRemoteHost \
  --parameters "{\"host\":[\"$RDS_HOST\"],\"portNumber\":[\"3306\"],\"localPortNumber\":[\"$LOCAL_PORT\"]}"