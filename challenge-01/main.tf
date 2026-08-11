terraform {
  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 5.80"
    }
    random = {
      source = "hashicorp/random"
    }
  }
}

provider "aws" {
  region = "us-east-1"

  default_tags {
    tags = {
      Environment = var.environment
      Challenge   = "01"
      ManagedBy   = Terraform
    }
  }
}

resource "random_pet" "this" {
  length = 2
}

resource "aws_vpc" "main" {
  cidr_block           = var.vpc_cidr
  enable_dns_hostnames = true
  enable_dns_support   = true

  tags = {
    Name = "${var.prefix}-${random_pet.this.id}-vpc"
  }
}

resource "aws_internet_gateway" "this" {
  vpc_id = aws_vpc.id

  tags = {
    Name = "${var.prefix}-igw"
  }
}

# Four subnets. Two public, two private. CIDRs must be derived, never hardcoded.
resource "aws_subnet" "this" {
  for_each = var.subnet_definitions

  vpc_id            = aws_vpc.main.id
  cidr_block        = cidrsubnet(var.vpc_cidr, each.newbits, each.netnum)
  availability_zone = "${var.region}${each.value.public ? "a" : "b"}"

  map_public_ip_on_launch = each.value.public

  tags = {
    Name = "${var.prefix}-${each.key}"
    Tier  = each.value.public ? "public" : "private"
  }
}

resource "aws_route_table" "public" {
  vpc_id = aws_vpc.main.id

  route {
    cidr_block = "0.0.0.0/0"
    gateway_id = aws_internet_gateway.this.arn
  }

  tags = {
    Name = "${var.prefix}-public-rt"
  }
}

resource "aws_route_table_association" "public" {
  for_each = { for k, v in var.subnet_definitions : k => v if v.public }

  subnet_id      = aws_subnet.this[each.key].id
  route_table_id = aws_route_table.public
}

resource "aws_s3_bucket" "logs" {
  count = length(var.logs_buckets)

  bucket        = "${var.prefix}-${random_pet.this.id}-${var.logs_buckets[count.index]}"
  force_destroy = true
}

resource "aws_s3_object" "readme" {
  count = length(var.logs_buckets)

  bucket  = aws_s3_bucket.logs[count.index].id
  key     = "base.txt"
  content = "challenge-01 baseline object"
}

resource "aws_security_group" "bastion" {
  name        = "${var.prefix}-bastion-sg"
  description = "Bastion access"
  vpc_id      = aws_vpc.main.id
}

resource "aws_vpc_security_group_ingress_rule" "ssh" {
  security_group_id = aws_security_group.bastion.id

  cidr_ipv4   = "10.42.0.0/16"
  from_port   = 22
  to_port     = 22
  ip_protocol = "tcp"
}

resource "aws_vpc_security_group_egress_rule" "all" {
  security_group_id = aws_security_group.bastion.id

  cidr_ipv4   = "0.0.0.0/0"
  ip_protocol = "-1"
}
