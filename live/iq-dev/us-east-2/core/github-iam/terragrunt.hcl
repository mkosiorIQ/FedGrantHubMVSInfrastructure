include "root" {
  path = find_in_parent_folders("root.hcl")
  expose = true
}

locals {
  ecr_arn_base = "arn:aws:ecr:${include.root.locals.aws_region}:${include.root.locals.account_id}"
}

terraform {
  source = "tfr:///terraform-aws-modules/iam/aws//wrappers/iam-role?version=6.4.0"
}

inputs = {
  defaults = {
    enable_github_oidc = true
    use_name_prefix = false
  }

  items = {
    # Allow the main code repository to push to ECR
    build = {
      name = "GitHubECRPushRole"
      oidc_wildcard_subjects = ["repo:mkosiorIQ/fedgranthub-application:*"],
      create_inline_policy = true,
      inline_policy_permissions = {
        PushEcr = {
          actions = [
            "ecr:CompleteLayerUpload",
            "ecr:UploadLayerPart",
            "ecr:InitiateLayerUpload",
            "ecr:BatchCheckLayerAvailability",
            "ecr:PutImage",
            "ecr:BatchGetImage",
            "ecr:GetDownloadUrlForLayer"
          ],
          effect = "Allow",
          resources = ["${local.ecr_arn_base}:repository/*"]
        },
        EcrToken = {
          effect = "Allow",
          actions = ["ecr:GetAuthorizationToken"],
          resources = ["*"]
        }
      }
    }
  }
}
