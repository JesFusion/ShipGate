variable "aws_region" {
  description = "AWS region every resource is created in"
  type        = string
  default     = "us-east-1"
}

variable "project_name" {
  description = "short name prefixed onto every resource for identification"
  type        = string
  default     = "shipgate"
}

variable "environment" {
  description = "deployment environment -- drives naming and the GitHub OIDC trust condition"
  type        = string
  default     = "production"
}

variable "container_image" {
  description = "full ECR image URI:tag the ECS task definition should run -- supplied by the deploy workflow, defaults to a placeholder so a first `terraform apply` doesn't fail before any image has been pushed"
  type        = string
  default     = "public.ecr.aws/docker/library/hello-world:latest"
}

variable "alert_email" {
  description = "email address subscribed to the SNS topic for CloudWatch alarms"
  type        = string
}

variable "github_org_repo" {
  description = "GitHub org/repo allowed to assume the OIDC roles, e.g. 'JesFusion/shipgate'"
  type        = string
}
