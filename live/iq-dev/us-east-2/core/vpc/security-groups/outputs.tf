
output "security_group_id" {
  description = "The ID of the security group created."
  value       = module.wrapper["hello_app"].security_group_id
}

output "security_group_ids" {
  description = "List of security group IDs created."
  value       = [module.wrapper["hello_app"].security_group_id]
}
