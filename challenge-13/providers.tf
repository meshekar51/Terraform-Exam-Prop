terraform {
  required_version = ">= 1.12.0"

  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 5.80"
    }
    archive = {
      source = "hashicorp/archive"
    }
  }
}

provider "aws" {
  region = "us-east-1"

  default_tags {
    tags = { Challenge = "13" }
  }
}

variable "prefix" {
  type = string
}

variable "stage" {
  type    = string
  default = "dev"
}

variable "feature_flags" {
  type = map(bool)
  default = {
    strict_mode = false
  }
}
