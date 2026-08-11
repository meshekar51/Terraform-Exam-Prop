#!/usr/bin/env bash
# Finds anything still standing. Run before you close the laptop.
set -uo pipefail
REGIONS="${REGIONS:-us-east-1 us-west-2 eu-west-1}"

echo "Searching for resources tagged Challenge=01..15"
for R in $REGIONS; do
  echo
  echo "== $R =="
  aws resourcegroupstaggingapi get-resources --region "$R" \
    --tag-filters Key=Challenge \
    --query 'ResourceTagMappingList[].ResourceARN' --output text 2>/dev/null |
    tr '\t' '\n' | grep -v '^$' || echo "  (none tagged)"

  echo "  -- expensive things that may be untagged --"
  aws ec2 describe-nat-gateways --region "$R" \
    --filter Name=state,Values=available \
    --query 'NatGateways[].NatGatewayId' --output text 2>/dev/null | tr '\t' '\n' | sed 's/^/  NAT  /' | grep -v '^  NAT  $'
  aws elbv2 describe-load-balancers --region "$R" \
    --query 'LoadBalancers[].LoadBalancerName' --output text 2>/dev/null | tr '\t' '\n' | sed 's/^/  ALB  /' | grep -v '^  ALB  $'
  aws rds describe-db-instances --region "$R" \
    --query 'DBInstances[].DBInstanceIdentifier' --output text 2>/dev/null | tr '\t' '\n' | sed 's/^/  RDS  /' | grep -v '^  RDS  $'
  aws ecs list-clusters --region "$R" \
    --query 'clusterArns' --output text 2>/dev/null | tr '\t' '\n' | sed 's/^/  ECS  /' | grep -v '^  ECS  $'
done

echo
echo "Anything listed above is still billing you."
