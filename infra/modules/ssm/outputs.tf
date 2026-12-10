output "parameter_arn_prefix" {
  value = "arn:aws:ssm:*:*:parameter/${var.project_name}/prod"
}
