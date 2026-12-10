resource "aws_iam_openid_connect_provider" "github" {
  url             = "https://token.actions.githubusercontent.com"
  client_id_list  = ["sts.amazonaws.com"]
  thumbprint_list = ["6938fd4d98bab03faadb97b34396831e3780aea1"]
}

locals {
  role_subject_patterns = {
    plan   = "repo:${var.github_org_repo}:ref:refs/heads/*"
    apply  = "repo:${var.github_org_repo}:environment:${var.environment}"
    deploy = "repo:${var.github_org_repo}:ref:refs/heads/main"
  }
}

data "aws_iam_policy_document" "trust_policy" {
  for_each = local.role_subject_patterns

  statement {
    effect  = "Allow"
    actions = ["sts:AssumeRoleWithWebIdentity"]

    principals {
      type        = "Federated"
      identifiers = [aws_iam_openid_connect_provider.github.arn]
    }

    condition {
      test     = "StringEquals"
      variable = "token.actions.githubusercontent.com:aud"
      values   = ["sts.amazonaws.com"]
    }

    condition {
      test     = "StringLike"
      variable = "token.actions.githubusercontent.com:sub"
      values   = [each.value]
    }
  }
}

resource "aws_iam_role" "plan" {
  name               = "${var.project_name}-gha-plan"
  assume_role_policy = data.aws_iam_policy_document.trust_policy["plan"].json
}

resource "aws_iam_role_policy_attachment" "plan_readonly" {
  role       = aws_iam_role.plan.name
  policy_arn = "arn:aws:iam::aws:policy/ReadOnlyAccess"
}

# Apply role is write-capable across ec2, iam, kms, s3 and ssm on '*'. The production environment
# approval is its only real gate.
resource "aws_iam_role" "apply" {
  name               = "${var.project_name}-gha-apply"
  assume_role_policy = data.aws_iam_policy_document.trust_policy["apply"].json
}

resource "aws_iam_role_policy" "apply_write" {
  name = "${var.project_name}-apply-write"
  role = aws_iam_role.apply.id

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Effect = "Allow"
      Action = [
        "ecr:*", "ecs:*", "rds:*", "ec2:*", "elasticloadbalancing:*",
        "iam:CreateRole", "iam:DeleteRole", "iam:AttachRolePolicy", "iam:DetachRolePolicy",
        "iam:PutRolePolicy", "iam:DeleteRolePolicy", "iam:GetRole", "iam:GetRolePolicy",
        "iam:ListRolePolicies", "iam:ListAttachedRolePolicies", "iam:PassRole", "iam:TagRole",
        "iam:CreateOpenIDConnectProvider", "iam:GetOpenIDConnectProvider", "iam:TagOpenIDConnectProvider",
        "ssm:*", "cloudwatch:*", "logs:*", "sns:*", "s3:*", "dynamodb:*", "kms:*",
      ]
      Resource = "*"
    }]
  })
}

resource "aws_iam_role" "deploy" {
  name               = "${var.project_name}-gha-deploy"
  assume_role_policy = data.aws_iam_policy_document.trust_policy["deploy"].json
}

# iam:PassRole on '*' lets this role attach any role to a task definition. Scope it to the task
# and execution roles.
resource "aws_iam_role_policy" "deploy_ecs_only" {
  name = "${var.project_name}-deploy-ecs-only"
  role = aws_iam_role.deploy.id

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Effect = "Allow"
      Action = [
        "ecs:UpdateService", "ecs:DescribeServices", "ecs:DescribeTaskDefinition",
        "ecs:RegisterTaskDefinition", "ecs:ListTaskDefinitions", "ecs:DescribeTasks",
        "iam:PassRole",
      ]
      Resource = "*"
    }]
  })
}

data "aws_iam_policy_document" "ecs_assume" {
  statement {
    effect  = "Allow"
    actions = ["sts:AssumeRole"]

    principals {
      type        = "Service"
      identifiers = ["ecs-tasks.amazonaws.com"]
    }
  }
}

resource "aws_iam_role" "ecs_execution" {
  name               = "${var.project_name}-ecs-execution"
  assume_role_policy = data.aws_iam_policy_document.ecs_assume.json
}

resource "aws_iam_role_policy_attachment" "ecs_execution_managed" {
  role       = aws_iam_role.ecs_execution.name
  policy_arn = "arn:aws:iam::aws:policy/service-role/AmazonECSTaskExecutionRolePolicy"
}

resource "aws_iam_role" "ecs_task" {
  name               = "${var.project_name}-ecs-task"
  assume_role_policy = data.aws_iam_policy_document.ecs_assume.json
}

# kms:Decrypt on '*' is broader than needed. Scope it to the SSM key's ARN.
resource "aws_iam_role_policy" "ecs_task_ssm_read" {
  name = "${var.project_name}-ecs-task-ssm-read"
  role = aws_iam_role.ecs_task.id

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Effect   = "Allow"
        Action   = ["ssm:GetParameter", "ssm:GetParameters"]
        Resource = "${var.ssm_parameter_arn_prefix}/*"
      },
      {
        Effect   = "Allow"
        Action   = ["kms:Decrypt"]
        Resource = "*"
      },
    ]
  })
}
