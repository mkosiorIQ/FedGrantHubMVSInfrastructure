include "root" {
  path = find_in_parent_folders("root.hcl")
  expose = true
}

locals {
  region = include.root.locals.aws_region
  account_id = include.root.locals.account_id
}

terraform {
  source = "tfr:///terraform-aws-modules/iam/aws//wrappers/iam-role?version=6.4.0"
}

inputs = {
  defaults = {
    use_name_prefix = false
    trust_policy_permissions = {
      AllowPodIdentityAssume = {
        effect = "Allow"
        principals = [
          {
            type        = "Service"
            identifiers = ["pods.eks.amazonaws.com"]
          }
        ]
        actions = [
          "sts:AssumeRole",
          "sts:TagSession"
        ]
      }
    }
  }

  items = {
    external-secrets = {
      name = "EKSExternalSecretsRole"
      policies = {
        AmazonSSMReadOnlyAccess = "arn:aws:iam::aws:policy/AmazonSSMReadOnlyAccess"
      }
      create_inline_policy = true
      inline_policy_permissions = {
        SecretsManagerAccess = {
          actions = [
            "secretsmanager:GetResourcePolicy",
            "secretsmanager:GetSecretValue",
            "secretsmanager:DescribeSecret",
            "secretsmanager:ListSecretVersionIds",
          ],
          effect = "Allow",
          resources = ["arn:aws:secretsmanager:${local.region}:${local.account_id}:*"]
        }
      }
    }
    efs-csi-driver = {
      # Ugly Pascal case but there's only so much you can
      # do with this many acronyms. This is straight from AWS
      name = "EKS_EFS_CSI_DriverRole"
      policies = {
        AmazonEFSCSIDriverPolicy = "arn:aws:iam::aws:policy/service-role/AmazonEFSCSIDriverPolicy"
      }
    }
    # This is for the ArgoCD management role that can assume into cluster roles
    # to manage ArgoCD in each cluster. It also allows pods in the
    # argocd namespace with the right service accounts to assume it,
    # so that we can use it for GitOps management of AWS resources via ArgoCD.
    #synccloud-api = {
    #  name = "EKSSyncCloudAPIRole"
    #  policies = {
    #    AmazonCognitoPowerUser = "arn:aws:iam::aws:policy/AmazonCognitoPowerUser"
    #  }
    #}
    argocd-management = {
      name = "ArgoCDManagementRole"
      create_inline_policy = true
      inline_policy_permissions = {
        AllowAssumeClusterRole = {
          effect = "Allow"
          actions = [
            "sts:AssumeRole",
            "sts:TagSession"
          ]
          resources = ["arn:aws:iam::${local.account_id}:role/*-argocd-cluster-role"]
        }
        ECRImageUpdaterAccess = {
          effect = "Allow"
          actions = [
            "ecr:GetAuthorizationToken",
            "ecr:BatchCheckLayerAvailability",
            "ecr:GetDownloadUrlForLayer",
            "ecr:BatchGetImage",
            "ecr:DescribeRepositories",
            "ecr:ListImages",
            "ecr:DescribeImages",
          ]
          resources = ["*"]
        }
      }
      trust_policy_permissions = {
        AllowPodIdentityAssume = {
          effect = "Allow"
          principals = [
            {
              type        = "Service"
              identifiers = ["pods.eks.amazonaws.com"]
            }
          ]
          actions = [
            "sts:AssumeRole",
            "sts:TagSession"
          ]
          condition = [
            {
              test = "StringEquals"
              variable = "aws:RequestTag/kubernetes-namespace"
              values = [
                "argocd"
              ]
            },
            {
              test = "StringEquals"
              variable = "aws:RequestTag/kubernetes-service-account"
              values = [
                "argocd-server",
                "argocd-application-controller",
                "argocd-applicationset-controller",
                "argocd-image-updater"
              ]
            }
          ]
        }
      }
    }
  }
}
