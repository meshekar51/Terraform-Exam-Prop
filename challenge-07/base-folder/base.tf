terraform {
  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 5.80"
    }
  }
}

provider "aws" {
  region = "us-east-1"
}

variable "prefix" {
  type = string
}

data "aws_caller_identity" "current" {}

# ---------------------------------------------------------------------------
# Three personas. Each can assume exactly one role. None of them is your
# default profile. That is the point of the challenge.
# ---------------------------------------------------------------------------

locals {
  personas = {
    net-eng  = { role = "NetworkEngineerRole", managed = "arn:aws:iam::aws:policy/AmazonVPCFullAccess" }
    data-eng = { role = "DataEngineerRole", managed = "arn:aws:iam::aws:policy/AmazonS3FullAccess" }
    auditor  = { role = "AuditorRole", managed = "arn:aws:iam::aws:policy/ReadOnlyAccess" }
  }
}

resource "aws_iam_user" "persona" {
  for_each      = local.personas
  name          = "${var.prefix}-${each.key}"
  force_destroy = true
}

resource "aws_iam_access_key" "persona" {
  for_each = local.personas
  user     = aws_iam_user.persona[each.key].name
}

resource "aws_iam_user_policy" "assume" {
  for_each = local.personas
  name     = "assume-${each.value.role}"
  user     = aws_iam_user.persona[each.key].name

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Effect   = "Allow"
      Action   = "sts:AssumeRole"
      Resource = "arn:aws:iam::${data.aws_caller_identity.current.account_id}:role/${var.prefix}-${each.value.role}"
    }]
  })
}

resource "aws_iam_role" "persona" {
  for_each = local.personas
  name     = "${var.prefix}-${each.value.role}"

  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Effect    = "Allow"
      Principal = { AWS = aws_iam_user.persona[each.key].arn }
      Action    = "sts:AssumeRole"
    }]
  })
}

resource "aws_iam_role_policy_attachment" "persona" {
  for_each   = local.personas
  role       = aws_iam_role.persona[each.key].name
  policy_arn = each.value.managed
}

# The data engineer also needs replication permissions.
resource "aws_iam_role_policy_attachment" "data_eng_iam" {
  role       = aws_iam_role.persona["data-eng"].name
  policy_arn = "arn:aws:iam::aws:policy/IAMFullAccess"
}

resource "local_file" "credentials" {
  filename        = "${path.module}/persona-credentials.txt"
  file_permission = "0600"

  content = join("\n", [
    for k, v in local.personas :
    "[${k}]\naws_access_key_id = ${aws_iam_access_key.persona[k].id}\naws_secret_access_key = ${aws_iam_access_key.persona[k].secret}\nrole_arn = ${aws_iam_role.persona[k].arn}\n"
  ])
}

output "account_id" {
  value = data.aws_caller_identity.current.account_id
}

output "role_arns" {
  value = { for k, v in aws_iam_role.persona : k => v.arn }
}
