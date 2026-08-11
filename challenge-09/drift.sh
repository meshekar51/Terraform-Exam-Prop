#!/usr/bin/env bash
# Simulates a 3am incident. Someone "just fixed it in the console".
# Run this AFTER the base apply, then go find what changed.
set -euo pipefail
: "${TF_VAR_prefix:?export TF_VAR_prefix first}"
REGION="${AWS_REGION:-us-east-1}"
P="$TF_VAR_prefix"

SG_ID=$(aws ec2 describe-security-groups --region "$REGION" \
  --filters "Name=group-name,Values=${P}-app-sg" --query 'SecurityGroups[0].GroupId' --output text)

mapfile -t IDS < <(aws ec2 describe-instances --region "$REGION" \
  --filters "Name=tag:Name,Values=${P}-app-*" "Name=instance-state-name,Values=running" \
  --query 'Reservations[].Instances[].InstanceId' --output text | tr '\t' '\n')

echo "==> drift 1: someone opened SSH to the world"
aws ec2 authorize-security-group-ingress --region "$REGION" --group-id "$SG_ID" \
  --protocol tcp --port 22 --cidr 0.0.0.0/0 >/dev/null

echo "==> drift 2: someone retagged an instance"
aws ec2 create-tags --region "$REGION" --resources "${IDS[0]}" \
  --tags Key=Owner,Value=jenkins Key=Tier,Value=web >/dev/null

echo "==> drift 3: someone enabled detailed monitoring"
aws ec2 monitor-instances --region "$REGION" --instance-ids "${IDS[1]}" >/dev/null

echo "==> drift 4: someone changed log retention"
aws logs put-retention-policy --region "$REGION" \
  --log-group-name "/${P}/app" --retention-in-days 30 >/dev/null

echo "==> drift 5: someone suspended bucket versioning"
aws s3api put-bucket-versioning --bucket "${P}-appconfig" \
  --versioning-configuration Status=Suspended

echo "==> drift 6: someone deleted a resource outright"
aws ec2 revoke-security-group-ingress --region "$REGION" --group-id "$SG_ID" \
  --protocol tcp --port 443 --cidr 10.0.0.0/8 >/dev/null

echo
echo "Six changes made out of band. Not all of them are equally detectable."
