# The app reads this path via ssm_parameter_prefix (src/app/config.py); the hardcoded 'prod'
# segment must match it.
resource "aws_ssm_parameter" "db_config" {
  name = "/${var.project_name}/prod/db"
  type = "SecureString"

  value = jsonencode({
    db_host     = var.db_endpoint
    db_name     = var.db_name
    db_user     = var.db_user
    db_password = var.db_password
  })
}
