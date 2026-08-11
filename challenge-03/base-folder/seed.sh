#!/usr/bin/env bash
# Challenge 03 — creates "legacy" infrastructure OUT OF BAND, using only the AWS CLI.
# Nothing here is tracked by Terraform. That is the point.
set -euo pipefail

: "${TF_VAR_prefix:?export TF_VAR_prefix to a unique lowercase string first}"
REGION="${AWS_REGION:-us-east-1}"
P="$TF_VAR_prefix"

echo "==> Region $REGION, prefix $P"

# --- S3 -------------------------------------------------------------------
aws s3api create-bucket --bucket "${P}-legacy-artifacts" --region "$REGION" >/dev/null
aws s3api put-bucket-versioning --bucket "${P}-legacy-artifacts" \
  --versioning-configuration Status=Enabled
aws s3api put-bucket-tagging --bucket "${P}-legacy-artifacts" \
  --tagging "TagSet=[{Key=Challenge,Value=03},{Key=Owner,Value=unknown}]"
aws s3api put-public-access-block --bucket "${P}-legacy-artifacts" \
  --public-access-block-configuration \
  "BlockPublicAcls=true,IgnorePublicAcls=true,BlockPublicPolicy=true,RestrictPublicBuckets=true"

# --- DynamoDB -------------------------------------------------------------
aws dynamodb create-table \
  --table-name "${P}-sessions" \
  --attribute-definitions AttributeName=session_id,AttributeType=S \
  --key-schema AttributeName=session_id,KeyType=HASH \
  --billing-mode PAY_PER_REQUEST \
  --tags Key=Challenge,Value=03 \
  --region "$REGION" >/dev/null

# --- IAM ------------------------------------------------------------------
aws iam create-role --role-name "${P}-legacy-app-role" \
  --assume-role-policy-document '{"Version":"2012-10-17","Statement":[{"Effect":"Allow","Principal":{"Service":"ec2.amazonaws.com"},"Action":"sts:AssumeRole"}]}' \
  --tags Key=Challenge,Value=03 >/dev/null

aws iam put-role-policy --role-name "${P}-legacy-app-role" \
  --policy-name "dynamo-read" \
  --policy-document '{"Version":"2012-10-17","Statement":[{"Effect":"Allow","Action":["dynamodb:GetItem","dynamodb:Query"],"Resource":"*"}]}'

aws iam create-instance-profile --instance-profile-name "${P}-legacy-app-profile" >/dev/null
aws iam add-role-to-instance-profile \
  --instance-profile-name "${P}-legacy-app-profile" \
  --role-name "${P}-legacy-app-role"

# --- VPC + SG + EC2 -------------------------------------------------------
VPC_ID=$(aws ec2 create-vpc --cidr-block 10.99.0.0/16 --region "$REGION" \
  --tag-specifications "ResourceType=vpc,Tags=[{Key=Name,Value=${P}-legacy-vpc},{Key=Challenge,Value=03}]" \
  --query 'Vpc.VpcId' --output text)

SUBNET_ID=$(aws ec2 create-subnet --vpc-id "$VPC_ID" --cidr-block 10.99.1.0/24 \
  --availability-zone "${REGION}a" --region "$REGION" \
  --tag-specifications "ResourceType=subnet,Tags=[{Key=Name,Value=${P}-legacy-subnet},{Key=Challenge,Value=03}]" \
  --query 'Subnet.SubnetId' --output text)

SG_ID=$(aws ec2 create-security-group --group-name "${P}-legacy-sg" \
  --description "legacy app" --vpc-id "$VPC_ID" --region "$REGION" \
  --tag-specifications "ResourceType=security-group,Tags=[{Key=Challenge,Value=03}]" \
  --query 'GroupId' --output text)

aws ec2 authorize-security-group-ingress --group-id "$SG_ID" \
  --protocol tcp --port 8080 --cidr 10.99.0.0/16 --region "$REGION" >/dev/null

AMI_ID=$(aws ec2 describe-images --owners amazon --region "$REGION" \
  --filters "Name=name,Values=al2023-ami-2023.*-x86_64" "Name=state,Values=available" \
  --query 'sort_by(Images,&CreationDate)[-1].ImageId' --output text)

sleep 10  # instance profile propagation

INSTANCE_ID=$(aws ec2 run-instances --image-id "$AMI_ID" --instance-type t3.micro \
  --subnet-id "$SUBNET_ID" --security-group-ids "$SG_ID" --region "$REGION" \
  --iam-instance-profile "Name=${P}-legacy-app-profile" \
  --tag-specifications "ResourceType=instance,Tags=[{Key=Name,Value=${P}-legacy-app},{Key=Challenge,Value=03},{Key=CostCentre,Value=4471}]" \
  --query 'Instances[0].InstanceId' --output text)

cat <<SUMMARY

==========================================================
  Legacy estate created. NONE of it is in Terraform state.
==========================================================
  bucket        ${P}-legacy-artifacts
  dynamodb      ${P}-sessions
  iam role      ${P}-legacy-app-role
  inline policy dynamo-read
  instance prof ${P}-legacy-app-profile
  vpc           $VPC_ID
  subnet        $SUBNET_ID
  security grp  $SG_ID
  sg ingress    (discover the rule id yourself)
  instance      $INSTANCE_ID
==========================================================
SUMMARY
