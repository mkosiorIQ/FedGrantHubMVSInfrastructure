# See [here](https://github.com/terraform-aws-modules/terraform-aws-ecr/blob/master/wrappers/README.md) for info
# about this module and why it uses a wrapper

include "root" {
  path = find_in_parent_folders("root.hcl")
}

terraform {
  source = "tfr:///terraform-aws-modules/ecr/aws//wrappers?version=3.2.0"
}

inputs = {
  # The default inputs for repositories
  defaults = {
    repository_encryption_type = "KMS"

    repository_read_write_access_arns = []
    repository_read_access_arns = []

    # Make tags immutable for security purposes, but allow cache
    repository_image_tag_mutability = "IMMUTABLE_WITH_EXCLUSION"
    repository_image_tag_mutability_exclusion_filter = [
      {
        filter = "cache"
        filter_type = "WILDCARD"
      }
    ]

    create_lifecycle_policy = false
  }

  # Values for each repository to create
  items = {
    web = {
      repository_name = "fedgranthubcloud/web"
    }
  }
}
