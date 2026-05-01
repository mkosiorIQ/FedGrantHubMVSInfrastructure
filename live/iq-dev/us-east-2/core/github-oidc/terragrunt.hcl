# The purpose of this is to allow GitHub Actions to 
# assume IAM roles in this account without having to 
# share credentials.
#
# See here: https://github.com/terraform-aws-modules/terraform-aws-iam/blob/master/modules/iam-oidc-provider/README.md
# 
# and here: https://docs.github.com/en/actions/how-tos/secure-your-work/security-harden-deployments/oidc-in-aws
#
# Note: this can only be created once *per account*

include "root" {
  path = find_in_parent_folders("root.hcl")
}

terraform {
  source = "tfr:///terraform-aws-modules/iam/aws//modules/iam-oidc-provider?version=6.4.0"
}

inputs = {
  url = "https://token.actions.githubusercontent.com"
}
