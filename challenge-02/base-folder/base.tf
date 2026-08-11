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

  default_tags {
    tags = {
      Challenge = "02"
    }
  }
}

variable "prefix" {
  type = string
}

# ---------------------------------------------------------------------------
# The legacy fleet. This is what production looks like today. Do not judge it,
# just do not break it.
# ---------------------------------------------------------------------------

locals {
  node_names = ["alpha", "bravo", "charlie", "delta", "echo"]
}

data "aws_ami" "al2023" {
  most_recent = true
  owners      = ["amazon"]

  filter {
    name   = "name"
    values = ["al2023-ami-2023.*-x86_64"]
  }
}

data "aws_vpc" "default" {
  default = true
}

resource "aws_security_group" "fleet" {
  name        = "${var.prefix}-fleet-sg"
  description = "legacy fleet"
  vpc_id      = data.aws_vpc.default.id
}

resource "aws_instance" "node" {
  count = length(local.node_names)

  ami                    = data.aws_ami.al2023.id
  instance_type          = "t3.micro"
  vpc_security_group_ids = [aws_security_group.fleet.id]

  tags = {
    Name = "${var.prefix}-node-${local.node_names[count.index]}"
    Role = count.index == 0 ? "leader" : "follower"
  }
}

resource "aws_ebs_volume" "data" {
  count = length(local.node_names)

  availability_zone = aws_instance.node[count.index].availability_zone
  size              = 1
  type              = "gp3"

  tags = {
    Name = "${var.prefix}-data-${local.node_names[count.index]}"
  }
}

resource "aws_volume_attachment" "data" {
  count = length(local.node_names)

  device_name = "/dev/sdh"
  volume_id   = aws_ebs_volume.data[count.index].id
  instance_id = aws_instance.node[count.index].id
}

resource "aws_eip" "node" {
  count = length(local.node_names)

  instance = aws_instance.node[count.index].id
  domain   = "vpc"

  tags = {
    Name = "${var.prefix}-eip-${local.node_names[count.index]}"
  }
}

output "node_ids" {
  value = { for i, n in local.node_names : n => aws_instance.node[i].id }
}

output "volume_ids" {
  value = { for i, n in local.node_names : n => aws_ebs_volume.data[i].id }
}

output "eip_allocations" {
  value = { for i, n in local.node_names : n => aws_eip.node[i].allocation_id }
}
