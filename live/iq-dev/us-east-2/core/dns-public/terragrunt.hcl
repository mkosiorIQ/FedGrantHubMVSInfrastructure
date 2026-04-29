# Terragrunt configuration for public DNS and ACM
# This module is independent — only needed for public-facing apps

include "root" {
  path = find_in_parent_folders("root.hcl")
}

inputs = {
  domain_name = "iq.fedgranthub.cloud"
  # Optionally, set tags or other module-specific variables here
}

# No dependencies — this module is independent
