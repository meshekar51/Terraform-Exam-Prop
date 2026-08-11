#!/usr/bin/env bash
# Emergency cleanup ONLY. If you use this instead of terraform destroy, you failed task 9.
set -uo pipefail
: "${TF_VAR_prefix:?}"
P="$TF_VAR_prefix"; REGION="${AWS_REGION:-us-east-1}"
aws ec2 describe-instances --filters "Name=tag:Name,Values=${P}-legacy-app" \
  --query 'Reservations[].Instances[?State.Name!=`terminated`].InstanceId' --output text |
  xargs -r aws ec2 terminate-instances --instance-ids >/dev/null
aws iam remove-role-from-instance-profile --instance-profile-name "${P}-legacy-app-profile" --role-name "${P}-legacy-app-role" 2>/dev/null
aws iam delete-instance-profile --instance-profile-name "${P}-legacy-app-profile" 2>/dev/null
aws iam delete-role-policy --role-name "${P}-legacy-app-role" --policy-name dynamo-read 2>/dev/null
aws iam delete-role --role-name "${P}-legacy-app-role" 2>/dev/null
aws dynamodb delete-table --table-name "${P}-sessions" --region "$REGION" >/dev/null 2>&1
aws s3 rb "s3://${P}-legacy-artifacts" --force 2>/dev/null
echo "VPC/subnet/SG left behind on purpose — delete manually once the instance is terminated."
