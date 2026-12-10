module "network" {
  source       = "./modules/network"
  project_name = var.project_name
}

module "ecr" {
  source       = "./modules/ecr"
  project_name = var.project_name
}

module "iam_oidc" {
  source           = "./modules/iam_oidc"
  project_name     = var.project_name
  github_org_repo  = var.github_org_repo
  environment      = var.environment
  ssm_parameter_arn_prefix = module.ssm.parameter_arn_prefix
}

# RDS uses public subnets because there is no NAT gateway; publicly_accessible=false and the
# security group are the only barriers.
module "rds" {
  source            = "./modules/rds"
  project_name      = var.project_name
  vpc_id            = module.network.vpc_id
  subnet_ids        = module.network.public_subnet_ids
  ecs_security_group_id = module.network.ecs_security_group_id
}

module "ssm" {
  source       = "./modules/ssm"
  project_name = var.project_name
  db_endpoint  = module.rds.db_endpoint
  db_name      = module.rds.db_name
  db_user      = module.rds.db_user
  db_password  = module.rds.db_password
}

module "alb" {
  source    = "./modules/alb"
  project_name = var.project_name
  vpc_id    = module.network.vpc_id
  subnet_ids = module.network.public_subnet_ids
  alb_security_group_id = module.network.alb_security_group_id
}

# log_group_name is a plain string, not an observability output, to avoid a module cycle. Nothing
# orders the log group before the service, so the first task can race it.
module "ecs" {
  source               = "./modules/ecs"
  project_name         = var.project_name
  container_image      = var.container_image
  subnet_ids           = module.network.public_subnet_ids
  ecs_security_group_id = module.network.ecs_security_group_id
  target_group_arn     = module.alb.target_group_arn
  task_role_arn        = module.iam_oidc.ecs_task_role_arn
  execution_role_arn   = module.iam_oidc.ecs_execution_role_arn
  log_group_name       = "/ecs/${var.project_name}"
  aws_region           = var.aws_region
}

module "observability" {
  source       = "./modules/observability"
  project_name = var.project_name
  alert_email  = var.alert_email
  ecs_cluster_name = module.ecs.cluster_name
  ecs_service_name = module.ecs.service_name
  alb_arn_suffix   = module.alb.alb_arn_suffix
  target_group_arn_suffix = module.alb.target_group_arn_suffix
}
