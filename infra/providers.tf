terraform {
  required_version = ">= 1.9.0"

  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 5.70"
    }
    random = {
      source  = "hashicorp/random"
      version = "~> 3.6"
    }
  }
}

provider "aws" {
  region = var.aws_region

  # default_tags apply to every resource, so cost reports and the teardown check can filter on
  # Project and ManagedBy.
  default_tags {
    tags = {
      Project   = "shipgate"
      ManagedBy = "terraform"
      Environment = var.environment
    }
  }
}
