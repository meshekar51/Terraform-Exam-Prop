# ---------------------------------------------------------------------------
# challenge-08 starter: this configuration works, and it leaks secrets into
# state, into logs, into outputs and into a local file. Your job is to make it
# stop, without changing what it provisions.
# ---------------------------------------------------------------------------

terraform {
  required_version = ">= 1.12.0"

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
    tags = { Challenge = "08" }
  }
}

variable "prefix" {
  type = string
}

variable "db_username" {
  type    = string
  default = "appadmin"
}

# LEAK 1
variable "db_password" {
  type    = string
  default = "Sup3rS3cret-ChangeMe!"
}

resource "random_password" "api_key" {
  length  = 32
  special = false
}

data "aws_vpc" "default" {
  default = true
}

data "aws_subnets" "default" {
  filter {
    name   = "vpc-id"
    values = [data.aws_vpc.default.id]
  }
}

resource "aws_db_subnet_group" "this" {
  name       = "${var.prefix}-dbsub"
  subnet_ids = data.aws_subnets.default.ids
}

resource "aws_security_group" "db" {
  name   = "${var.prefix}-db-sg"
  vpc_id = data.aws_vpc.default.id
}

# LEAK 2
resource "aws_db_instance" "this" {
  identifier             = "${var.prefix}-db"
  engine                 = "postgres"
  engine_version         = "16"
  instance_class         = "db.t4g.micro"
  allocated_storage      = 20
  db_name                = "appdb"
  username               = var.db_username
  password               = var.db_password
  skip_final_snapshot    = true
  publicly_accessible    = false
  db_subnet_group_name   = aws_db_subnet_group.this.name
  vpc_security_group_ids = [aws_security_group.db.id]
}

# LEAK 3
resource "aws_ssm_parameter" "api_key" {
  name  = "/${var.prefix}/api-key"
  type  = "String"
  value = random_password.api_key.result
}

# LEAK 4
resource "local_file" "app_env" {
  filename = "${path.module}/app.env"
  content  = <<-ENV
    DB_HOST=${aws_db_instance.this.address}
    DB_USER=${var.db_username}
    DB_PASS=${var.db_password}
    API_KEY=${random_password.api_key.result}
  ENV
}

# LEAK 5
output "connection_string" {
  value = "postgres://${var.db_username}:${var.db_password}@${aws_db_instance.this.endpoint}/appdb"
}

output "api_key" {
  value = random_password.api_key.result
}
