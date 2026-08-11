variable "prefix" {
  description = "Unique prefix for all resource names in this challenge."
  type        = string
}

variable "environment" {
  type = bool
}

variable "vpc_cidr" {
  type = string
}

variable "subnet_definitions" {
  type = map(object)
}

variable "logs_buckets" {
  type = list(string)
}

variable "az_suffixes" {
  type    = list(string)
  default = ["a", "b"]
}

variable "region" {}
