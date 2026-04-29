include "root" {
  path = find_in_parent_folders("root.hcl")
}

dependency "vpc" {
  config_path = ".."
}

terraform {
  source = "tfr:///terraform-aws-modules/security-group/aws//wrappers?version=5.3.1"
}

locals {
  tags = {
    Unit = "core-security-groups"
    Module = "terraform-aws-security-group"
  }
}

inputs = {
  defaults = {
    vpc_id = dependency.vpc.outputs.vpc_id
    tags = local.tags
  }

  items = {
    hello_app = {
      name                = "allow-hello-app"
      description         = "Allow HTTP to Hello App"
      ingress_rules       = ["http-80-tcp"]
      ingress_cidr_blocks = ["0.0.0.0/0"]
      egress_rules        = ["all-all"]
      egress_cidr_blocks  = ["0.0.0.0/0"]
    }

#    postgres = {
#      name = "allow-postgres"
#      description = "Allow access to postgres from private subnets"
#      ingress_rules = ["postgresql-tcp"]
#      ingress_cidr_blocks = dependency.vpc.outputs.private_subnet_cidr_blocks
#    }
#    efs = {
#      name = "allow-efs"
#      description = "Allow access to EFS mount targets from private subnets"
#      ingress_rules = ["nfs-tcp"]
#      ingress_cidr_blocks = dependency.vpc.outputs.private_subnet_cidr_blocks
#    }
  }
}
