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
  region = "us-east-1"

  default_tags {
    tags = { Challenge = "06" }
  }
}

variable "prefix" {
  type = string
}

variable "vpc_cidr" {
  type    = string
  default = "10.60.0.0/16"
}
