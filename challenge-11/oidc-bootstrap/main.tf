# ---------------------------------------------------------------------------
# Bootstrap: the ONLY thing you are allowed to apply with long-lived keys.
# Everything after this authenticates via OIDC with no stored secrets.
# ---------------------------------------------------------------------------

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

variable "azure_devops_org" {
  description = "Your Azure DevOps organisation name."
  type        = string
}

variable "azure_devops_project" {
  type = string
}

variable "service_connection_name" {
  type = string
}

# TASK 2: the OIDC provider, the trust policy and the permission policy go here.
# Deliberately left blank. The subject claim format is the part people get wrong.
