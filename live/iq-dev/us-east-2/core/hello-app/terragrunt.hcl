include "root" {
  path = find_in_parent_folders("root.hcl")
}

dependency "vpc" {
  config_path = "../vpc"
}
dependency "security_groups" {
  config_path = "../vpc/security-groups"
}

terraform {
  source = "./"
}

inputs = {
  ami_id             = "ami-0e427c419c2f31d94"
  subnet_id          = dependency.vpc.outputs.private_subnets[0]
  security_group_id  = dependency.security_groups.outputs.security_group_id
}
