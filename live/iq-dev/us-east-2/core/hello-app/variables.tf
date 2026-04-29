variable "ami_id" {
  description = "The AMI to use for the instance. Use a recent Amazon Linux 2 AMI."
  type        = string
}

variable "subnet_id" {
  description = "The subnet to launch the instance in."
  type        = string
}

variable "security_group_id" {
  description = "The security group to associate with the instance."
  type        = string
}
