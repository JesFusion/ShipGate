# Deploy and rollback workflows read these via `terraform output -raw`; renaming one breaks CI.
output "ecr_repository_url" {
  value = module.ecr.repository_url
}

output "ecs_cluster_name" {
  value = module.ecs.cluster_name
}

output "ecs_service_name" {
  value = module.ecs.service_name
}

output "alb_dns_name" {
  value = module.alb.alb_dns_name
}

output "rds_endpoint" {
  value     = module.rds.db_endpoint
  sensitive = true
}

output "plan_role_arn" {
  value = module.iam_oidc.plan_role_arn
}

output "apply_role_arn" {
  value = module.iam_oidc.apply_role_arn
}

output "deploy_role_arn" {
  value = module.iam_oidc.deploy_role_arn
}
