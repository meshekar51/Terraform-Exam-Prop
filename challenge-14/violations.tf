# ---------------------------------------------------------------------------
# challenge-14: this configuration violates SEVEN governance rules on purpose.
# You will write the policies that catch them, then fix the configuration.
# Do not fix anything until your policies fail on it.
# ---------------------------------------------------------------------------

terraform {
  required_version = ">= 1.12.0"

  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 5.80"
    }
  }
}

provider "aws" {
  region = "ap-northeast-3"
}

variable "prefix" {
  type = string
}

data "aws_vpc" "default" {
  default = true
}

resource "aws_s3_bucket" "public_reports" {
  bucket        = "${var.prefix}-reports"
  force_destroy = true
}

resource "aws_s3_bucket_public_access_block" "public_reports" {
  bucket                  = aws_s3_bucket.public_reports.id
  block_public_acls       = false
  block_public_policy     = false
  ignore_public_acls      = false
  restrict_public_buckets = false
}

resource "aws_security_group" "wide_open" {
  name   = "${var.prefix}-open"
  vpc_id = data.aws_vpc.default.id

  ingress {
    from_port   = 0
    to_port     = 65535
    protocol    = "tcp"
    cidr_blocks = ["0.0.0.0/0"]
  }

  egress {
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }
}

resource "aws_instance" "oversized" {
  ami                    = "ami-0abcdef1234567890"
  instance_type          = "m5.24xlarge"
  vpc_security_group_ids = [aws_security_group.wide_open.id]

  root_block_device {
    encrypted = false
  }
}

resource "aws_db_instance" "unencrypted" {
  identifier          = "${var.prefix}-legacy-db"
  engine              = "mysql"
  instance_class      = "db.m5.4xlarge"
  allocated_storage   = 500
  username            = "root"
  password            = "changeme123"
  storage_encrypted   = false
  skip_final_snapshot = true
  publicly_accessible = true
}

resource "aws_iam_role" "too_powerful" {
  name = "${var.prefix}-admin"

  assume_role_policy = jsonencode({
    Version   = "2012-10-17"
    Statement = [{ Effect = "Allow", Principal = { AWS = "*" }, Action = "sts:AssumeRole" }]
  })
}

resource "aws_iam_role_policy" "star" {
  name = "star"
  role = aws_iam_role.too_powerful.id

  policy = jsonencode({
    Version   = "2012-10-17"
    Statement = [{ Effect = "Allow", Action = "*", Resource = "*" }]
  })
}
