terraform {
  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 5.80"
    }
  }

  # TASK 3: the backend block goes here.
}

provider "aws" {
  region = "us-east-1"

  default_tags {
    tags = {
      Challenge = "05"
      Workspace = terraform.workspace
    }
  }
}

variable "prefix" {
  type = string
}

locals {
  # TASK 4: this map must drive per-workspace CIDR allocation.
  cidr_by_workspace = {
    default = "10.10.0.0/16"
    dev     = "10.20.0.0/16"
    prod    = "10.30.0.0/16"
  }
}

resource "aws_vpc" "this" {
  cidr_block           = local.cidr_by_workspace[terraform.workspace]
  enable_dns_hostnames = true

  tags = {
    Name = "${var.prefix}-${terraform.workspace}-vpc"
  }
}

resource "aws_subnet" "this" {
  for_each = toset(["a", "b"])

  vpc_id            = aws_vpc.this.id
  cidr_block        = cidrsubnet(aws_vpc.this.cidr_block, 8, index(["a", "b"], each.key) + 1)
  availability_zone = "us-east-1${each.key}"

  tags = {
    Name = "${var.prefix}-${terraform.workspace}-subnet-${each.key}"
  }
}
