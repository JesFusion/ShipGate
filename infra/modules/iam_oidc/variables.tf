variable "project_name" {
  type = string
}

variable "environment" {
  type = string
}

variable "github_org_repo" {
  description = "e.g. 'JesFusion/shipgate' -- used to build the OIDC subject-claim trust conditions"
  type        = string
}

variable "ssm_parameter_arn_prefix" {
  description = "ARN prefix (no trailing /*) for the SSM parameters the ECS task role may read"
  type        = string
}

