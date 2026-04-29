include "root" {
  path = find_in_parent_folders("root.hcl")
}

generate "providers_extra" {
  path      = "providers_extra.tf"
  if_exists = "overwrite_terragrunt"
  contents  = <<EOF
provider "awsutils" {
  region = "us-east-2"
}
EOF
}

dependency "vpc" {
  config_path = "../vpc"
}

dependency "security_groups" {
  config_path = "../vpc/security-groups"
}

dependency "transit_gateway" {
  config_path = "../transit-gateway"
}

terraform {
  source = "tfr:///cloudposse/ec2-client-vpn/aws?version=2.0.0"
}

locals {
  #saml_metadata = sops_decrypt_file("./secrets/saml-metadata.xml") # Assuming you have sops set up for decryption, otherwise use file() to read the SAML metadata
  saml_metadata = file("./secrets/saml-metadata.xml") # Use file() if the SAML metadata is not encrypted or if you don't have sops set up
  #saml_metadata = "" # Placeholder, replace with actual SAML metadata or decryption logic
  # VPCs reachable via the transit gateway
  tgw_cidrs = ["10.1.0.0/16"]

  tags = {
    Unit = "core-vpn"
    Module = "ec2-client-vpn"
  }
}

inputs = {
  # Just needs to be a set of IPs that don't intersect with our VPC
  client_cidr = "10.250.0.0/22"
  organization_name = "FedGrantHub"
  name = "client-vpn"

  vpc_id = dependency.vpc.outputs.vpc_id
  associated_subnets = dependency.vpc.outputs.private_subnets

  # This is assuming that our VPC cidr is 10.0.0.0/16
  # See: https://stackoverflow.com/a/63405806
  dns_servers = ["10.0.0.2"]

  authorization_rules = concat(
    [
      {
        name = "allow-vpc"
        description = "Allow VPN to connect to VPC"
        target_network_cidr = dependency.vpc.outputs.vpc_cidr_block
        authorize_all_groups = true
      },
      {
        name = "allow-internet"
        description = "Allow VPN to connect to the internet"
        target_network_cidr = "0.0.0.0/0"
        authorize_all_groups = true
      },
    ],
    [for i, cidr in local.tgw_cidrs : {
      name                 = "allow-tgw-${i}"
      description          = "Allow VPN to reach ${cidr} via transit gateway"
      target_network_cidr  = cidr
      authorize_all_groups = true
    }]
  )

  # Note: you *must* have a route per private subnet. If you get put
  # on a subnet without a route, you won't have internet access.
  # https://docs.aws.amazon.com/vpn/latest/clientvpn-admin/intermittent-access.html
  additional_routes = concat(
    [
      for i, subnet_id in dependency.vpc.outputs.private_subnets : {
        name                   = "internet-${i}"
        destination_cidr_block = "0.0.0.0/0"
        description            = "Internet route"
        target_vpc_subnet_id   = subnet_id
      }
    ],
    flatten([
      for cidr in local.tgw_cidrs : [
        for i, subnet_id in dependency.vpc.outputs.private_subnets : {
          name                   = "tgw-${cidr}-${i}"
          destination_cidr_block = cidr
          description            = "Transit gateway route to ${cidr}"
          target_vpc_subnet_id   = subnet_id
        }
      ]
    ])
  )

  authentication_type = "federated-authentication"
  saml_metadata_document = local.saml_metadata

  logging_enabled = true
  logging_stream_name = "connections"

  tags = local.tags
}