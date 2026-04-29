include "root" {
  path = find_in_parent_folders("root.hcl")
}

terraform {
  source = "../transit-gateway"
}

# Optionally, add inputs or dependencies here if needed
